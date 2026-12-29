package mz.rota

import android.content.Context
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * O motor Flutter do gateway não pertence a esta atividade: vive em
 * [MotorGateway] e continua a correr (mantido pelo [ServicoGateway]) depois de
 * a app ser fechada. Reabrir a app volta a mostrar o mesmo motor, com o mesmo
 * estado.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        MotorGateway.canal?.atividade = this
    }

    override fun onDestroy() {
        if (MotorGateway.canal?.atividade === this) {
            MotorGateway.canal?.atividade = null
        }
        super.onDestroy()
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        MotorGateway.obter(context)

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        MotorGateway.canal?.aoResultadoPermissoes(requestCode)
    }
}
