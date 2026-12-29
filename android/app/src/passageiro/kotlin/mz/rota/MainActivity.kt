package mz.rota

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Canal `mz.rota/telefone`: abrir o marcador com um número (sem permissão de
 * chamada: a pessoa carrega em ligar) e a folha de partilha do Android.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mz.rota/telefone")
            .setMethodCallHandler { chamada, resultado ->
                val intencao = when (chamada.method) {
                    "ligar" -> {
                        val numero = chamada.argument<String>("numero").orEmpty()
                            .filter { it.isDigit() || it == '+' }
                        Intent(Intent.ACTION_DIAL, Uri.parse("tel:$numero"))
                    }
                    "partilhar" -> Intent.createChooser(
                        Intent(Intent.ACTION_SEND)
                            .setType("text/plain")
                            .putExtra(Intent.EXTRA_TEXT, chamada.argument<String>("texto").orEmpty()),
                        null,
                    )
                    else -> null
                }
                if (intencao == null) {
                    resultado.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    startActivity(intencao)
                    resultado.success(true)
                } catch (_: ActivityNotFoundException) {
                    resultado.success(false)
                }
            }
    }
}
