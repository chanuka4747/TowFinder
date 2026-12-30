# TowFinder

Flutter web application for roadside assistance in Sri Lanka. Customers find verified, available providers by straight-line distance from their GPS position. Providers quote in LKR and open Google Maps directions after accepting. Customers approve the quote before the provider starts the journey.

## Preview

Open the [TowFinder preview](https://towfinder-ict-2022-47--redesign-wgau8iqr.web.app) and select **Get started**, then **Try demo mode**. Choose a service, request assistance, approve a sample quotation, complete the journey and rate the service. The demo uses local sample data and resets when you leave. The preview channel is temporary.

The sign-in screen includes **Forgot password?**. Enter the registered email address before requesting a reset link. Live accounts require Firebase Email/Password Authentication and Firestore.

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
