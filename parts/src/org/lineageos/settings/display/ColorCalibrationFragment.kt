/*
 * SPDX-FileCopyrightText: Paranoid Android
 * SPDX-License-Identifier: Apache-2.0
 */

package org.lineageos.settings.display

import android.os.Bundle
import android.view.Menu
import android.view.MenuInflater
import android.view.MenuItem
import androidx.preference.ListPreference
import androidx.preference.Preference
import androidx.preference.PreferenceManager
import com.android.settingslib.widget.SettingsBasePreferenceFragment
import org.lineageos.settings.Constants
import org.lineageos.settings.CustomSeekBarPreference
import org.lineageos.settings.R

class ColorCalibrationFragment : SettingsBasePreferenceFragment(),
    Preference.OnPreferenceChangeListener {

    private var presetPref: ListPreference? = null
    private var redPref: CustomSeekBarPreference? = null
    private var greenPref: CustomSeekBarPreference? = null
    private var bluePref: CustomSeekBarPreference? = null

    override fun onCreatePreferences(savedInstanceState: Bundle?, rootKey: String?) {
        setPreferencesFromResource(R.xml.color_calibration, rootKey)
        setHasOptionsMenu(true)

        val prefs = context?.let { PreferenceManager.getDefaultSharedPreferences(it) }
        val r = prefs?.getInt(Constants.KEY_PCC_RED, 100) ?: 100
        val g = prefs?.getInt(Constants.KEY_PCC_GREEN, 100) ?: 100
        val b = prefs?.getInt(Constants.KEY_PCC_BLUE, 100) ?: 100
        val preset = prefs?.getString(Constants.KEY_PCC_PRESET, ColorCalibrationUtils.PRESET_DEFAULT)
            ?: ColorCalibrationUtils.PRESET_DEFAULT

        presetPref = findPreference<ListPreference>(Constants.KEY_PCC_PRESET)?.apply {
            value = preset
            onPreferenceChangeListener = this@ColorCalibrationFragment
        }
        redPref = findPreference<CustomSeekBarPreference>(Constants.KEY_PCC_RED)?.apply {
            value = r
            onPreferenceChangeListener = this@ColorCalibrationFragment
        }
        greenPref = findPreference<CustomSeekBarPreference>(Constants.KEY_PCC_GREEN)?.apply {
            value = g
            onPreferenceChangeListener = this@ColorCalibrationFragment
        }
        bluePref = findPreference<CustomSeekBarPreference>(Constants.KEY_PCC_BLUE)?.apply {
            value = b
            onPreferenceChangeListener = this@ColorCalibrationFragment
        }

        ColorCalibrationUtils.applyRgb(r, g, b)
    }

    override fun onCreateOptionsMenu(menu: Menu, inflater: MenuInflater) {
        inflater.inflate(R.menu.color_calibration_menu, menu)
    }

    override fun onOptionsItemSelected(item: MenuItem): Boolean {
        if (item.itemId == R.id.pcc_reset) {
            applyPreset(ColorCalibrationUtils.PRESET_DEFAULT)
            return true
        }
        return super.onOptionsItemSelected(item)
    }

    override fun onPreferenceChange(preference: Preference, newValue: Any?): Boolean {
        val prefs = context?.let { PreferenceManager.getDefaultSharedPreferences(it) } ?: return false
        when (preference) {
            presetPref -> {
                val presetKey = newValue as? String ?: return false
                if (presetKey != ColorCalibrationUtils.PRESET_CUSTOM) {
                    applyPreset(presetKey)
                }
                return true
            }
            redPref, greenPref, bluePref -> {
                val v = newValue as? Int ?: return false
                val r = if (preference == redPref) v else (redPref?.value ?: 100)
                val g = if (preference == greenPref) v else (greenPref?.value ?: 100)
                val b = if (preference == bluePref) v else (bluePref?.value ?: 100)
                presetPref?.value = ColorCalibrationUtils.PRESET_CUSTOM
                prefs.edit().putString(Constants.KEY_PCC_PRESET, ColorCalibrationUtils.PRESET_CUSTOM).apply()
                ColorCalibrationUtils.applyRgb(r, g, b)
                return true
            }
        }
        return false
    }

    private fun applyPreset(presetKey: String) {
        val (r, g, b) = ColorCalibrationUtils.PRESET_RGB[presetKey] ?: Triple(100, 100, 100)
        val prefs = context?.let { PreferenceManager.getDefaultSharedPreferences(it) }
        prefs?.edit()
            ?.putString(Constants.KEY_PCC_PRESET, presetKey)
            ?.putInt(Constants.KEY_PCC_RED, r)
            ?.putInt(Constants.KEY_PCC_GREEN, g)
            ?.putInt(Constants.KEY_PCC_BLUE, b)
            ?.apply()
        presetPref?.value = presetKey
        redPref?.value = r
        greenPref?.value = g
        bluePref?.value = b
        ColorCalibrationUtils.applyRgb(r, g, b)
    }
}
