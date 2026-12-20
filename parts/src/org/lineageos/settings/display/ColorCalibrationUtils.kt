/*
 * SPDX-FileCopyrightText: Paranoid Android
 * SPDX-License-Identifier: Apache-2.0
 */

package org.lineageos.settings.display

import android.content.Context
import android.os.IBinder
import android.os.Parcel
import android.os.RemoteException
import android.os.ServiceManager
import android.util.Log
import androidx.preference.PreferenceManager
import org.lineageos.settings.Constants

object ColorCalibrationUtils {
    private const val TAG = "ColorCalibration"
    private const val TRANSACTION_SET_COLOR_MATRIX = 1015
    private const val SURFACE_COMPOSER_TOKEN = "android.ui.ISurfaceComposer"

    const val PRESET_DEFAULT = "default"
    const val PRESET_D65_SRGB = "d65_srgb"
    const val PRESET_CINEMA_P3 = "cinema_p3"
    const val PRESET_COOL = "cool"
    const val PRESET_WARM = "warm"
    const val PRESET_CUSTOM = "custom"

    val PRESET_RGB: Map<String, Triple<Int, Int, Int>> = mapOf(
        PRESET_DEFAULT to Triple(100, 100, 100),
        PRESET_D65_SRGB to Triple(100, 97, 91),
        PRESET_CINEMA_P3 to Triple(100, 95, 88),
        PRESET_COOL to Triple(93, 97, 100),
        PRESET_WARM to Triple(100, 92, 82),
    )

    @JvmStatic
    fun applySaved(context: Context) {
        val prefs = PreferenceManager.getDefaultSharedPreferences(context)
        val r = prefs.getInt(Constants.KEY_PCC_RED, 100)
        val g = prefs.getInt(Constants.KEY_PCC_GREEN, 100)
        val b = prefs.getInt(Constants.KEY_PCC_BLUE, 100)
        applyRgb(r, g, b)
    }

    @JvmStatic
    fun applyRgb(redPct: Int, greenPct: Int, bluePct: Int) {
        val r = redPct.coerceIn(0, 100) / 100.0f
        val g = greenPct.coerceIn(0, 100) / 100.0f
        val b = bluePct.coerceIn(0, 100) / 100.0f

        val sf: IBinder = ServiceManager.getService("SurfaceFlinger") ?: run {
            Log.e(TAG, "SurfaceFlinger service not found")
            return
        }

        val data = Parcel.obtain()
        try {
            data.writeInterfaceToken(SURFACE_COMPOSER_TOKEN)
            if (redPct == 100 && greenPct == 100 && bluePct == 100) {
                data.writeInt(0)
            } else {
                // Column-major 4x4 diagonal matrix routes to HWCColorModeStc::SetColorTransform (SDE PCC).
                data.writeInt(1)
                val mat = floatArrayOf(
                    r, 0f, 0f, 0f,
                    0f, g, 0f, 0f,
                    0f, 0f, b, 0f,
                    0f, 0f, 0f, 1f,
                )
                for (v in mat) {
                    data.writeFloat(v)
                }
            }
            sf.transact(TRANSACTION_SET_COLOR_MATRIX, data, null, 0)
        } catch (e: RemoteException) {
            Log.e(TAG, "Failed to apply PCC matrix ($redPct/$greenPct/$bluePct)", e)
        } finally {
            data.recycle()
        }
    }
}
