package com.distribuidora.paucara.distribuidora

import android.app.usage.NetworkStats
import android.app.usage.NetworkStatsManager
import android.content.Context
import android.net.ConnectivityManager
import android.os.Build
import android.os.Process

/**
 * Lee el consumo de red que Android registra para esta app (API, imágenes,
 * mapas, websocket y segundo plano). Consultar el propio UID no requiere permisos.
 */
object ConsumoDatos {
    private const val UN_DIA_MS = 24L * 60 * 60 * 1000

    fun consultar(context: Context, desde: Long): Map<String, Any> {
        val manager =
            context.getSystemService(Context.NETWORK_STATS_SERVICE) as NetworkStatsManager
        // Android descarta los tramos (de ~2 h) que terminan después de "hasta":
        // se pide un día de más para incluir el tramo en curso.
        val hasta = System.currentTimeMillis() + UN_DIA_MS

        val tramos = ArrayList<Map<String, Any>>()
        @Suppress("DEPRECATION")
        val redes = listOf(
            "movil" to ConnectivityManager.TYPE_MOBILE,
            "wifi" to ConnectivityManager.TYPE_WIFI
        )
        for ((nombre, tipo) in redes) {
            val stats: NetworkStats? =
                manager.queryDetailsForUid(tipo, null, desde, hasta, Process.myUid())
            stats ?: continue
            try {
                val bucket = NetworkStats.Bucket()
                while (stats.hasNextBucket()) {
                    stats.getNextBucket(bucket)
                    tramos.add(
                        mapOf(
                            "red" to nombre,
                            "inicio" to bucket.startTimeStamp,
                            "bajada" to bucket.rxBytes,
                            "subida" to bucket.txBytes
                        )
                    )
                }
            } finally {
                stats.close()
            }
        }

        return mapOf(
            "tramos" to tramos,
            // Antes de Android 10 los datos móviles pueden venir incompletos
            "movilConfiable" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q),
            // Para reconocer el teléfono en el reporte de la web
            "modelo" to "${Build.MANUFACTURER} ${Build.MODEL}".trim(),
            "version" to (versionApp(context) ?: "")
        )
    }

    private fun versionApp(context: Context): String? = try {
        context.packageManager.getPackageInfo(context.packageName, 0).versionName
    } catch (e: Exception) {
        null
    }
}
