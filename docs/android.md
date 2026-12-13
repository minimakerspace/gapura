# Android prototype

The Kotlin app under `android/` uses Android Views and the system WebView. It saves named HTTP and HTTPS device addresses locally and opens each visit in its own WebView profile.

## Build and install

Use JDK 17 and Android SDK Platform 36 with Build Tools 35.0.0. Open `android/` in Android Studio and run the `app` configuration on a device, or use the Gradle Wrapper from that directory.

```sh
cd android
./gradlew :app:assembleDebug
./gradlew :app:installDebug
```

The debug APK is written to `android/app/build/outputs/apk/debug/app-debug.apk`. For installation over USB, enable USB debugging and approve the computer on the Android device.

The prototype targets API 36, supports Android 9 (API 28) and later, and needs a WebView provider that supports AndroidX WebKit's `MULTI_PROFILE` feature to open sessions. [AndroidX WebView profiles](https://developer.android.com/reference/androidx/webkit/WebViewCompat#setProfile(android.webkit.WebView,java.lang.String))

## Open a device

1. Join the hardware's Wi-Fi access point or a LAN that can reach it. If Android asks whether to stay on a network without internet access, confirm that you want to stay connected.
2. In Gapura, choose **Add device** and save a name and full address, such as `http://192.168.4.1/` or `http://controller.local:8080/ui/`.
3. Select the device from the list. For HTTP, confirm the address and that you are on the intended device network.
4. Use **Edit** to rename the entry, change the address, or remove it.

If a `.local` host name fails to resolve, try the device’s IP address on the same network.

Gapura keeps the displayed page on the saved HTTP or HTTPS origin and uses the system's certificate validation. Each open or retry gets a new WebView profile. Gapura requests deletion when the session closes and retries cleanup on later opens if the provider still has the profile loaded. Returning from Wi-Fi settings or a detected network switch requires a fresh open. [AndroidX profile removal behavior](https://developer.android.com/reference/androidx/webkit/ProfileStore#deleteProfile(java.lang.String))

## Physical-device checks

| Check | Expected result |
| --- | --- |
| Save, edit, and remove | The entries reflect the changes and survive app relaunch. Invalid addresses get inline feedback. |
| Open a local interface | HTML and JavaScript load on a trusted private-IP HTTP endpoint. Test a same-origin form, status request, or WebSocket update where the firmware supports it. |
| Open trusted HTTPS | A valid certificate works. A certificate error produces a device connection message. |
| Open two profiles at the same URL | Store a cookie and a `localStorage` value on the first visit. Open the second profile and verify that its first request and page start without the first session's values. Repeat on two separate access points that serve the same IP address. |
| Change networks or background the app | Gapura closes the active session after a detected LAN change or when the viewer leaves the foreground. Open the device again after confirming its network. |
| Disconnect and retry | An unreachable endpoint produces a connection message. After reconnecting, **Try again** opens the saved URL in a new session. |

Record the Android version, WebView version, network setup, and hardware firmware version for each run. [Hardware compatibility guide](hardware-compatibility.md)
