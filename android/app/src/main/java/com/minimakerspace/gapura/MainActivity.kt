package com.minimakerspace.gapura

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import org.json.JSONException
import java.util.UUID

class MainActivity : Activity() {
    private val library by lazy { DeviceLibrary(this) }
    private var devices = emptyList<SavedDevice>()
    private lateinit var rows: LinearLayout
    private lateinit var emptyState: View
    private lateinit var addButton: Button

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)
        findViewById<View>(R.id.library_root).applyGapuraWindowInsets()
        rows = findViewById(R.id.device_list)
        emptyState = findViewById(R.id.empty_library)
        addButton = findViewById(R.id.add_device)
        addButton.setOnClickListener { showEditor() }
    }

    override fun onResume() {
        super.onResume()
        try {
            devices = library.load()
            addButton.isEnabled = true
            findViewById<TextView>(R.id.empty_title).setText(R.string.empty_library)
            findViewById<TextView>(R.id.empty_message).setText(R.string.empty_library_message)
            renderLibrary()
        } catch (_: JSONException) {
            showLibraryError()
        } catch (_: ClassCastException) {
            showLibraryError()
        }
    }

    private fun showLibraryError() {
        addButton.isEnabled = false
        rows.removeAllViews()
        emptyState.visibility = View.VISIBLE
        findViewById<TextView>(R.id.empty_title).setText(R.string.library_error)
        findViewById<TextView>(R.id.empty_message).setText(R.string.library_error_message)
    }

    private fun renderLibrary() {
        rows.removeAllViews()
        emptyState.visibility = if (devices.isEmpty()) View.VISIBLE else View.GONE
        for (device in devices) {
            val row = layoutInflater.inflate(R.layout.device_row, rows, false)
            row.clipToOutline = true
            row.findViewById<TextView>(R.id.device_name).text = device.name
            row.findViewById<TextView>(R.id.device_address).text = device.address.url
            row.findViewById<View>(R.id.open_device).setOnClickListener {
                startActivity(
                    Intent(this, DeviceActivity::class.java).putExtra(DeviceActivity.EXTRA_ID, device.id),
                )
            }
            row.findViewById<Button>(R.id.edit_device).apply {
                contentDescription = getString(R.string.edit_device_named, device.name)
                setOnClickListener { showEditor(device) }
            }
            rows.addView(row)
        }
    }

    private fun showEditor(device: SavedDevice? = null) {
        val form = layoutInflater.inflate(R.layout.device_editor, null)
        val name = form.findViewById<EditText>(R.id.name_input)
        val url = form.findViewById<EditText>(R.id.url_input)
        name.setText(device?.name)
        url.setText(device?.address?.url)

        val builder = AlertDialog.Builder(this)
            .setTitle(if (device == null) R.string.add_device else R.string.edit_device)
            .setView(form)
            .setNegativeButton(android.R.string.cancel, null)
            .setPositiveButton(R.string.save, null)
        if (device != null) {
            builder.setNeutralButton(R.string.remove) { _, _ -> confirmRemoval(device) }
        }

        val dialog = builder.show()
        dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener {
            val displayName = name.text.toString().trim()
            val address = DeviceAddress.parse(url.text.toString())
            if (displayName.isEmpty()) {
                name.error = getString(R.string.name_required)
                name.requestFocus()
            } else if (address == null) {
                url.error = getString(R.string.invalid_address)
                url.requestFocus()
            } else {
                val saved = SavedDevice(device?.id ?: UUID.randomUUID().toString(), displayName, address)
                val savedSuccessfully = saveLibrary { current ->
                    if (device == null) current + saved else current.map {
                        if (it.id == device.id) saved else it
                    }
                }
                if (savedSuccessfully) dialog.dismiss()
            }
        }
    }

    private fun confirmRemoval(device: SavedDevice) {
        AlertDialog.Builder(this)
            .setTitle(R.string.remove_device)
            .setMessage(getString(R.string.remove_device_message, device.name))
            .setNegativeButton(android.R.string.cancel, null)
            .setPositiveButton(R.string.remove) { _, _ ->
                saveLibrary { current -> current.filterNot { it.id == device.id } }
            }
            .show()
    }

    private fun saveLibrary(change: (List<SavedDevice>) -> List<SavedDevice>): Boolean {
        val updated = runCatching {
            val current = change(library.load())
            current.takeIf(library::save)
        }.getOrNull()
        if (updated == null) {
            Toast.makeText(this, R.string.save_error, Toast.LENGTH_LONG).show()
            return false
        }
        devices = updated
        renderLibrary()
        return true
    }
}
