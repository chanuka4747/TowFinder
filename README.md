# TowFinder

Flutter web application for roadside assistance in Sri Lanka. Customers find verified, available providers by straight-line distance from their GPS position. Providers quote in LKR and open Google Maps directions after accepting. Customers approve the quote before the provider starts the journey.

## Live app

Open [TowFinder on Vercel](https://towfinder.vercel.app) or [Firebase Hosting](https://towfinder-ict-2022-47.web.app). Select **Get started**, then **Try demo mode**. Switch between the two dashboards to send a request, accept it, approve the quote, start a simulated journey and submit a review.

Signed-in customers can open **Find help → Test providers** to try five sample providers per service. Test requests use local data and reset when you leave. Real requests use the nearest verified, available provider by their last online GPS position.

## Android

[Download the Android test APK](https://github.com/chanuka4747/TowFinder/releases/download/android-v1.0.0/TowFinder.apk)

Use Flutter 3.50.4, Java 21 and Android SDK 36. The registered Android application ID is `lk.towfinder.towfinder`. Use the same Firebase project configuration described below, with its Android app ID in the build configuration.

```sh
flutter pub get
flutter build apk --debug --dart-define-from-file=../towfinder-config.json
```

The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`. The provider must keep the job screen open during the journey to send GPS updates. Google Maps opens the driving route. The in-app map shows the latest position and the path recorded while the screen is open.

## Firebase setup

1. Create a Firebase project, register a web app, enable Email/Password Authentication and create the default Cloud Firestore database.
2. Install Flutter stable and the Firebase CLI. Sign in using `firebase login`.
3. Create a local configuration file outside the repository, e.g. `../towfinder-config.json`, using the web app configuration values.

```json
{
  "PROJECT_ID": "projectId",
  "API_KEY": "apiKey",
  "APP_ID": "appId",
  "SENDER_ID": "messagingSenderId"
}
```

4. Replace PROJECT_ID below with the Firebase project ID.

```sh
flutter pub get
firebase deploy --only firestore:rules --project PROJECT_ID
flutter run -d chrome --dart-define-from-file=../towfinder-config.json
```

5. Register an account and create an empty document at `admins/{uid}` using the Firebase console. Use the Authentication UID. Register a separate provider, save its business profile and GPS base, verify it in the Admin tab and switch on availability.
6. Register a customer, grant GPS access, select a service and submit a request. Check that the provider receives it, accepts with a quote and can open navigation. Approve the quote, start the journey, complete the job and submit a review.

## Hosting

```sh
flutter build web --release --dart-define-from-file=../towfinder-config.json
firebase deploy --only hosting --project PROJECT_ID
```

Use HTTPS or localhost for browser geolocation. Firestore rules restrict private location reads to the customer and the assigned provider during accepted, approved and travelling states. Each completed request supports one review. The default service list applies when the categories collection is empty. To customize it, add one document per service with the service name as its ID.
