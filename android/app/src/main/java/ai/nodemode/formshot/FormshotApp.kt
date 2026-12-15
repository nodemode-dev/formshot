package ai.nodemode.formshot

import android.app.Application

class FormshotApp : Application() {
    val engine: Engine by lazy { Engine(this) }
}
