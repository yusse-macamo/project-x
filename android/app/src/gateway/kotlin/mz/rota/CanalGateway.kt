package mz.rota

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.telephony.SmsManager
import android.telephony.SubscriptionInfo
import android.telephony.SubscriptionManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Canal `mz.rota/gateway_sms`. Usa o contexto da aplicação (não o da
 * atividade) para continuar a enviar com a app fechada; a [atividade] só é
 * precisa para pedir permissões.
 */
class CanalGateway(private val contexto: Context) : MethodChannel.MethodCallHandler {
    var atividade: Activity? = null

    private val principal = Handler(Looper.getMainLooper())
    private val preferencias = contexto.getSharedPreferences("gateway_sms", Context.MODE_PRIVATE)
    private var resultadoPermissao: MethodChannel.Result? = null
    private var proximoPedido = 0

    override fun onMethodCall(chamada: MethodCall, resultado: MethodChannel.Result) {
        when (chamada.method) {
            "temPermissao" -> resultado.success(permissoesEmFalta().isEmpty())
            "pedirPermissao" -> pedirPermissao(resultado)
            "listarSims" -> resultado.success(listarSims())
            "simEscolhido" -> resultado.success(preferencias.getInt(CHAVE_SIM, -1).takeIf { it >= 0 })
            "escolherSim" -> {
                val id = chamada.argument<Int>("id")
                preferencias.edit().apply {
                    if (id == null) remove(CHAVE_SIM) else putInt(CHAVE_SIM, id)
                }.apply()
                resultado.success(null)
            }
            "enviar" -> {
                val telefone = chamada.argument<String>("telefone")
                val mensagem = chamada.argument<String>("mensagem")
                if (telefone.isNullOrBlank() || mensagem.isNullOrBlank()) {
                    resultado.error("pedido_invalido", "Sem telefone ou sem mensagem.", null)
                } else {
                    enviar(telefone, mensagem, resultado)
                }
            }
            "iniciarServico" -> {
                ServicoGateway.iniciar(contexto)
                resultado.success(null)
            }
            "pararServico" -> {
                ServicoGateway.parar(contexto)
                resultado.success(null)
            }
            "servicoAtivo" -> resultado.success(ServicoGateway.aCorrer)
            "bateriaSemRestricoes" -> {
                val energia = contexto.getSystemService(Context.POWER_SERVICE) as PowerManager
                resultado.success(energia.isIgnoringBatteryOptimizations(contexto.packageName))
            }
            "pedirBateriaSemRestricoes" -> {
                contexto.startActivity(
                    Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                        .setData(Uri.parse("package:${contexto.packageName}"))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                resultado.success(null)
            }
            else -> resultado.notImplemented()
        }
    }

    // Permissões ---------------------------------------------------------------

    private fun permissoesNecessarias(): List<String> {
        val lista = mutableListOf(Manifest.permission.SEND_SMS, Manifest.permission.READ_PHONE_STATE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            lista.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        return lista
    }

    private fun permissoesEmFalta(): List<String> = permissoesNecessarias().filter {
        contexto.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
    }

    private fun tem(permissao: String) =
        contexto.checkSelfPermission(permissao) == PackageManager.PERMISSION_GRANTED

    private fun pedirPermissao(resultado: MethodChannel.Result) {
        val emFalta = permissoesEmFalta()
        val ativa = atividade
        if (emFalta.isEmpty()) {
            resultado.success(true)
            return
        }
        if (ativa == null) {
            resultado.success(false)
            return
        }
        resultadoPermissao?.success(false)
        resultadoPermissao = resultado
        ativa.requestPermissions(emFalta.toTypedArray(), CODIGO_PERMISSAO)
    }

    fun aoResultadoPermissoes(codigo: Int) {
        if (codigo == CODIGO_PERMISSAO) {
            resultadoPermissao?.success(permissoesEmFalta().isEmpty())
            resultadoPermissao = null
        }
    }

    // Cartões SIM --------------------------------------------------------------

    @SuppressLint("MissingPermission")
    private fun simsAtivos(): List<SubscriptionInfo> {
        if (!tem(Manifest.permission.READ_PHONE_STATE)) return emptyList()
        val gestor = contexto.getSystemService(SubscriptionManager::class.java) ?: return emptyList()
        return gestor.activeSubscriptionInfoList ?: emptyList()
    }

    private fun listarSims(): List<Map<String, Any?>> = simsAtivos().map { sim ->
        @Suppress("DEPRECATION")
        val numero = sim.number
        mapOf(
            "id" to sim.subscriptionId,
            "ranhura" to sim.simSlotIndex + 1,
            "operadora" to (sim.carrierName?.toString()?.takeIf { it.isNotBlank() }
                ?: sim.displayName?.toString()),
            "numero" to numero?.takeIf { it.isNotBlank() },
        )
    }

    /** `null` quando o SIM escolhido já não está no telemóvel. */
    private fun gestorSms(): SmsManager? {
        val escolhido = preferencias.getInt(CHAVE_SIM, -1)
        val base: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            contexto.getSystemService(SmsManager::class.java)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getDefault()
        }
        if (escolhido < 0) return base
        if (simsAtivos().none { it.subscriptionId == escolhido }) return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            base.createForSubscriptionId(escolhido)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getSmsManagerForSubscriptionId(escolhido)
        }
    }

    // Envio --------------------------------------------------------------------

    /**
     * Responde só quando o Android diz como correu o envio de todas as partes
     * (ou ao fim de [ESPERA_MS], se a confirmação nunca chegar).
     */
    private fun enviar(telefone: String, mensagem: String, resultado: MethodChannel.Result) {
        if (!tem(Manifest.permission.SEND_SMS)) {
            resultado.error("sem_permissao", "Sem permissão para enviar SMS.", null)
            return
        }
        val gestor = gestorSms()
        if (gestor == null) {
            resultado.error("sim_indisponivel", "O cartão SIM escolhido não está ativo.", null)
            return
        }
        val partes = gestor.divideMessage(mensagem)
        val pedido = proximoPedido++
        val acao = "${contexto.packageName}.SMS_ENVIADA.$pedido"
        var porResponder = partes.size
        var primeiroErro: Int? = null
        var respondido = false

        lateinit var recetor: BroadcastReceiver
        fun responder(codigoErro: Int?, semResposta: Boolean = false) {
            if (respondido) return
            respondido = true
            try {
                contexto.unregisterReceiver(recetor)
            } catch (_: IllegalArgumentException) {
            }
            when {
                semResposta -> resultado.error("sem_resposta", "O telemóvel não confirmou o envio.", null)
                codigoErro == null -> resultado.success(null)
                else -> resultado.error(codigoDeErro(codigoErro), "Falhou o envio (código $codigoErro).", null)
            }
        }

        recetor = object : BroadcastReceiver() {
            override fun onReceive(c: Context, intencao: Intent) {
                if (resultCode != Activity.RESULT_OK && primeiroErro == null) {
                    primeiroErro = resultCode
                }
                porResponder--
                if (porResponder <= 0) responder(primeiroErro)
            }
        }
        val filtro = IntentFilter(acao)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            contexto.registerReceiver(recetor, filtro, Context.RECEIVER_NOT_EXPORTED)
        } else {
            contexto.registerReceiver(recetor, filtro)
        }

        val confirmacoes = ArrayList<PendingIntent>()
        for (i in partes.indices) {
            confirmacoes.add(
                PendingIntent.getBroadcast(
                    contexto,
                    pedido * 100 + i,
                    Intent(acao).setPackage(contexto.packageName),
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT,
                ),
            )
        }
        try {
            if (partes.size == 1) {
                gestor.sendTextMessage(telefone, null, mensagem, confirmacoes[0], null)
            } else {
                gestor.sendMultipartTextMessage(telefone, null, partes, confirmacoes, null)
            }
        } catch (e: Exception) {
            if (!respondido) {
                respondido = true
                try {
                    contexto.unregisterReceiver(recetor)
                } catch (_: IllegalArgumentException) {
                }
                resultado.error("falha_envio", e.message ?: "Falhou o envio.", null)
            }
            return
        }
        principal.postDelayed({ responder(null, semResposta = true) }, ESPERA_MS)
    }

    private fun codigoDeErro(codigo: Int): String = when (codigo) {
        SmsManager.RESULT_ERROR_NO_SERVICE -> "sem_rede_movel"
        SmsManager.RESULT_ERROR_RADIO_OFF -> "modo_aviao"
        SmsManager.RESULT_ERROR_LIMIT_EXCEEDED -> "limite_excedido"
        SmsManager.RESULT_ERROR_SHORT_CODE_NOT_ALLOWED,
        SmsManager.RESULT_ERROR_SHORT_CODE_NEVER_ALLOWED -> "numero_nao_permitido"
        else -> "falha_envio"
    }

    companion object {
        private const val CHAVE_SIM = "sim_escolhido"
        private const val CODIGO_PERMISSAO = 4201
        private const val ESPERA_MS = 60_000L
    }
}
