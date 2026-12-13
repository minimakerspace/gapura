package com.minimakerspace.gapura

import android.content.Context
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

internal data class SavedDevice(val id: String, val name: String, val address: DeviceAddress)

internal class DeviceLibrary(context: Context) {
    private val preferences = context.getSharedPreferences("device_library", Context.MODE_PRIVATE)

    fun load(): List<SavedDevice> {
        val records = JSONArray(preferences.getString(KEY_DEVICES, "[]"))
        return List(records.length()) { index ->
            val record = records.getJSONObject(index)
            val address = DeviceAddress.parse(record.getString("url"))
                ?: throw JSONException("Invalid saved device URL")
            SavedDevice(record.getString("id"), record.getString("name"), address)
        }
    }

    fun save(devices: List<SavedDevice>): Boolean {
        val records = JSONArray()
        for (device in devices) {
            records.put(
                JSONObject()
                    .put("id", device.id)
                    .put("name", device.name)
                    .put("url", device.address.url),
            )
        }
        return preferences.edit().putString(KEY_DEVICES, records.toString()).commit()
    }

    private companion object {
        const val KEY_DEVICES = "devices"
    }
}
