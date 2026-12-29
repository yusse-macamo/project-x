package mz.rota

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Um só motor Flutter por processo, partilhado pela atividade e pelo serviço. */
object MotorGateway {
    private const val ID_MOTOR = "gateway"
    private const val CANAL = "mz.rota/gateway_sms"

    var canal: CanalGateway? = null
        private set

    fun obter(contexto: Context): FlutterEngine {
        FlutterEngineCache.getInstance().get(ID_MOTOR)?.let { return it }
        val aplicacao = contexto.applicationContext
        val motor = FlutterEngine(aplicacao)
        val novoCanal = CanalGateway(aplicacao)
        MethodChannel(motor.dartExecutor.binaryMessenger, CANAL)
            .setMethodCallHandler(novoCanal)
        canal = novoCanal
        motor.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        FlutterEngineCache.getInstance().put(ID_MOTOR, motor)
        return motor
    }
}
