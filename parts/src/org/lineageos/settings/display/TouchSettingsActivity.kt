/*
 * SPDX-FileCopyrightText: Paranoid Android
 * SPDX-License-Identifier: Apache-2.0
 */

package org.lineageos.settings.display

import android.content.Context
import android.os.Bundle
import androidx.preference.Preference
import androidx.preference.PreferenceManager
import androidx.preference.SwitchPreferenceCompat
import com.android.settingslib.collapsingtoolbar.CollapsingToolbarBaseActivity
import com.android.settingslib.widget.SettingsBasePreferenceFragment
import org.lineageos.settings.Constants
import org.lineageos.settings.R
import org.lineageos.settings.utils.FileUtils

class TouchSettingsActivity : CollapsingToolbarBaseActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        supportFragmentManager.beginTransaction().replace(
            com.android.settingslib.collapsingtoolbar.R.id.content_frame,
            TouchSettingsFragment(),
            "TouchSettings",
        ).commit()
    }
}

class TouchSettingsFragment : SettingsBasePreferenceFragment(),
    Preference.OnPreferenceChangeListener {

    companion object {
        const val MAX_POLL_NODE = "/sys/class/touch/touch_dev/max_poll_rate"

        @JvmStatic
        fun applySaved(context: Context) {
            val prefs = PreferenceManager.getDefaultSharedPreferences(context)
            val enabled = prefs.getBoolean(Constants.KEY_TOUCH_MAX_POLL, true)
            FileUtils.writeLine(MAX_POLL_NODE, if (enabled) "1" else "0")
        }
    }

    override fun onCreatePreferences(savedInstanceState: Bundle?, rootKey: String?) {
        setPreferencesFromResource(R.xml.touch_settings, rootKey)
        val pref = findPreference<SwitchPreferenceCompat>(Constants.KEY_TOUCH_MAX_POLL)
        val prefs = context?.let { PreferenceManager.getDefaultSharedPreferences(it) }
        val enabled = prefs?.getBoolean(Constants.KEY_TOUCH_MAX_POLL, true) ?: true
        pref?.isChecked = enabled
        pref?.onPreferenceChangeListener = this
    }

    override fun onPreferenceChange(preference: Preference, newValue: Any?): Boolean {
        if (preference.key == Constants.KEY_TOUCH_MAX_POLL) {
            val enabled = newValue as? Boolean ?: return false
            FileUtils.writeLine(MAX_POLL_NODE, if (enabled) "1" else "0")
            return true
        }
        return false
    }
}
