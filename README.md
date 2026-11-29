# FireSafe

**FireSafe: A Mobile Application for Product Ordering and Service Requests of Marcus Fire Protection Trading**

A Flutter mobile app for CCE106 (University of Mindanao). Customers can browse fire protection products, request quotations, book services, and track the extinguishers and alarms they own. The owner and staff can price quotations, manage inventory by serial number, and handle service jobs.

## Features

**Customer**
- Register, sign in, and reset password
- Browse and search the product catalog by category
- Add products to a quotation basket and send a quotation request
- Accept or decline a quoted price
- Request a service (refilling, inspection, installation, maintenance)
- Track service requests and quotations by status
- My Units: owned units with serial number, warranty, and next refill or test date

**Owner and staff**
- Dashboard with pending quotations, low stock, factory defects, and overdue jobs
- Price quotations and mark orders as delivered
- Inventory by serial number, with factory defect checks
- Add and edit products
- Assign service jobs to staff and update their status

## Built with

- Flutter (Dart) with Material 3
- Firebase Authentication (email and password)
- Cloud Firestore (database), protected by `firestore.rules`
- go_router (navigation) and provider (state)

## Running the app

1. Install Flutter and run `flutter pub get`.
2. The app uses the Firebase project set up in `lib/firebase_options.dart`. To use your own project, run `flutterfire configure`.
3. Publish `firestore.rules` in Firebase Console → Firestore Database → Rules.
4. Create the business accounts in Firebase Console → Authentication:
   `owner@firesafe.test` (owner), `staff@firesafe.test` and `staff2@firesafe.test` (staff).
   Anyone who registers in the app is a customer.
5. Run `flutter run`. Sign in as the owner first: the sample products are saved to Firestore on the owner's first sign-in.

## Tests

```
flutter test
```

## Project structure

```
lib/
  app/        theme and routes
  core/       models, data (repositories), utils, shared widgets
  features/   auth, customer, owner, profile screens
assets/       logo and product photos
```
