package mz.rota

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Serviço em primeiro plano: mantém o processo (e o motor Flutter que
 * consulta a fila) vivo com a app fechada e o ecrã desligado. Se o Android o
 * matar, volta a arrancar (START_STICKY) e o Dart religa-se sozinho ao ver
 * [aCorrer].
 */
class ServicoGateway : Service() {
    private var bloqueio: PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        aCorrer = true
        MotorGateway.obter(applicationContext)
        val notificacao = criarNotificacao()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(ID_NOTIFICACAO, notificacao, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(ID_NOTIFICACAO, notificacao)
        }
        val energia = getSystemService(Context.POWER_SERVICE) as PowerManager
        bloqueio = energia.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "rota:gateway").apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int = START_STICKY

    override fun onDestroy() {
        aCorrer = false
        bloqueio?.release()
        bloqueio = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun criarNotificacao(): Notification {
        val gestor = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            gestor.createNotificationChannel(
                NotificationChannel(ID_CANAL, "Envio de códigos", NotificationManager.IMPORTANCE_LOW),
            )
        }
        val abrir = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val construtor = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, ID_CANAL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return construtor
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("ROTA Gateway ligado")
            .setContentText("A enviar os códigos de entrada pelo cartão SIM.")
            .setContentIntent(abrir)
            .setOngoing(true)
            .build()
    }

    companion object {
        private const val ID_CANAL = "gateway"
        private const val ID_NOTIFICACAO = 1

        @Volatile
        var aCorrer = false
            private set

        fun iniciar(contexto: Context) {
            val intencao = Intent(contexto, ServicoGateway::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                contexto.startForegroundService(intencao)
            } else {
                contexto.startService(intencao)
            }
        }

        fun parar(contexto: Context) {
            contexto.stopService(Intent(contexto, ServicoGateway::class.java))
        }
    }
}
