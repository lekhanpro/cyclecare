package com.lekhanpro.cyclecare.health

import android.os.Bundle
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import com.lekhanpro.cyclecare.R

/**
 * "Why does CycleCare want this?", opened by Android from the Health Connect
 * permission screens. Android 13 and older and Android 14 and later ask with
 * different intents, see the manifest.
 *
 * Fixed words and nothing else. It shows no record, reads no storage and leads
 * nowhere, so it needs no PIN and gives no way around the app lock.
 */
class HealthRationaleActivity : AppCompatActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.health_rationale)
        findViewById<TextView>(R.id.health_rationale_close).setOnClickListener { finish() }
    }
}
