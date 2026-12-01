# MyIP Softphone — Flutter SIP client starter

A Groundwire-inspired Android SIP softphone starter using the maintained `sip_ua` Flutter package (SIP over WebSocket/TCP signalling + WebRTC audio media).

## Included
- SIP account configuration (SIP user, auth user, password, domain, WebSocket URL)
- SIP registration and connection status
- Dial pad and outgoing voice call
- Incoming call accept/reject
- In-call mute, hold/unhold, DTMF, hang up
- Basic recent-call list (in-memory only)

## Important limitations
This is a working-source starter, not a verified release APK. It must be built and tested with Flutter/Android SDK on a real Android phone and a compatible SIP PBX. The SIP server must provide a WebSocket SIP endpoint and WebRTC-compatible DTLS-SRTP media. Ordinary UDP-only SIP accounts (many traditional providers) will not connect with this implementation.

Reliable incoming calls while Android has killed the app require provider/PBX push support (RFC 8599 or a push gateway) and Android foreground/Telecom integration. This starter does not claim that background push is implemented.

## Build
1. Install Flutter stable and Android Studio/Android SDK.
2. Run `flutter create myip_softphone`.
3. Replace `myip_softphone/pubspec.yaml` and `myip_softphone/lib/main.dart` with the files here.
4. In Android `app/src/main/AndroidManifest.xml`, add the permissions shown in `android_permissions.txt`.
5. Run `flutter pub get`.
6. Run `flutter run` on an Android phone.

## SIP server requirements
- SIP over secure WebSocket (WSS) is recommended.
- WebRTC audio with DTLS-SRTP enabled.
- Configure codecs compatible with WebRTC (Opus, PCMU/PCMA, G.722 as supported by your PBX).
- For Asterisk, enable `http.conf`, `res_http_websocket`, `res_pjsip_transport_websocket`, and a WebRTC endpoint with `webrtc=yes`, DTLS certificate, ICE/STUN/TURN as needed.

## Package/API
Uses `sip_ua: ^1.1.0`. Package docs: https://pub.dev/packages/sip_ua


## Build APK with GitHub Actions (phone-only workflow)
1. Upload all project files and folders to a GitHub repository (including hidden `.github/workflows/android.yml`).
2. Open the repository's Actions tab and enable Actions if prompted.
3. Select `Build MyIP Softphone APK` and tap `Run workflow` (or push to `main`).
4. When the run completes successfully, open the run page and download the `myip-softphone-release-apk` artifact.
5. Extract the downloaded artifact ZIP to get `app-release.apk`.

This workflow attempts a build; it does not guarantee the current starter source compiles or that SIP calling works with every provider. Fix any compiler errors shown in the Actions log before installing.
