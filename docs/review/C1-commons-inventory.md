# C1 — commons package inventory (lib/, read-only scan)

| Class | File | What it does (<=12 words) | Kind (atom / molecule / domain / util / model / state) | Theme-driven? (Y / N — cite) | State | 3rd-party packages used | LOC of file | Flags |
|---|---|---|---|---|---|---|---|---|
| GoogleSignInService (abstract) | lib/src/auth/google_sign_in_service.dart | Abstraction over Google sign-in so apps can swap or fake it | domain: auth | n/a (no widget) | n/a (abstract service) | none (flutter/foundation only) | 53 | none |
| GoogleSignInResult | lib/src/auth/google_sign_in_service.dart | Immutable email, displayName and idToken of signed-in account | model | n/a (no widget) | n/a (immutable model) | none (flutter/foundation only) | 53 | none |
| GoogleSignInServiceImpl | lib/src/auth/google_sign_in_service_impl.dart | Plugin-backed Google sign-in with memoized initialization | domain: auth | n/a (no widget) | n/a (service class) | google_sign_in ^7.2.0 | 60 | none |
| LoginStrings (abstract) | lib/src/auth/login_screen_impl.dart | Contract for every login string plus email/password validators | domain: auth | n/a (no widget) | n/a (abstract contract) | none | 59 | hardcoded English: lib/src/auth/login_screen_impl.dart:21 |
| LoginAsyncData (abstract) | lib/src/auth/login_screen_impl.dart | Loading, error and auth state as ValueNotifier getters | state | n/a (no widget) | n/a (ValueNotifier-based contract) | none | 59 | none |
| LoginServiceCallbacks (abstract) | lib/src/auth/login_screen_impl.dart | Login, Google sign-in and post-auth navigation contract | domain: auth | n/a (no widget) | n/a (abstract contract) | none | 59 | hardcoded English: lib/src/auth/login_screen_impl.dart:53 |
| LoginScreen | lib/src/auth/login_screen.dart | Contract-driven presentational login form screen | molecule: auth | Y — lib/src/auth/login_screen.dart:102 | stateful | none | 203 | none |
| AppException (sealed) | lib/src/network/app_exception.dart | Base typed network failure carrying user-facing message | model | n/a (no widget) | n/a (plain class) | none | 54 | none |
| AppClientException | lib/src/network/app_exception.dart | HTTP 4xx request-rejected failure with status code | model | n/a (no widget) | n/a (plain class) | none | 54 | none |
| AppServerException | lib/src/network/app_exception.dart | HTTP 5xx server-side failure with status code | model | n/a (no widget) | n/a (plain class) | none | 54 | none |
| AppTimeoutException | lib/src/network/app_exception.dart | Connect, send or receive timeout failure | model | n/a (no widget) | n/a (plain class) | none | 54 | none |
| AppOfflineException | lib/src/network/app_exception.dart | Device offline or connection-refused failure | model | n/a (no widget) | n/a (plain class) | none | 54 | none |
| AppUnexpectedException | lib/src/network/app_exception.dart | Unclassified, cancelled or malformed-response failure | model | n/a (no widget) | n/a (plain class) | none | 54 | none |
| DioApiClient | lib/src/network/dio_api_client.dart | Dio wrapper: bearer header, TTL GET cache, error mapping | util | n/a (no widget) | n/a (plain class) | dio ^5.9.2 | 236 | hardcoded English: lib/src/network/dio_api_client.dart:70 |
| ApiClientException | lib/src/network/dio_api_client.dart | Thrown when response JSON shape is unexpected | model | n/a (no widget) | n/a (plain class) | none | 236 | hardcoded English: lib/src/network/dio_api_client.dart:214 |
| RetryInterceptor | lib/src/network/retry_interceptor.dart | Retries idempotent GETs on transient failures with linear backoff | util | n/a (no widget) | n/a (dio Interceptor) | dio ^5.9.2 | 71 | none |
| ComponentThemes | lib/src/theme/component_themes.dart | Assembles complete Material 3 ThemeData from a ColorScheme | util | Y — lib/src/theme/component_themes.dart:45 | n/a (static builder) | none | 160 | none |
| AppTypography | lib/src/theme/typography.dart | Builds Material 2021 TextTheme with weight and spacing overrides | util | Y — lib/src/theme/typography.dart:9 | n/a (static builder) | none | 65 | none |
| ButtonThemes | lib/src/theme/groups/button_themes.dart | Elevated, filled, outlined, text, icon and FAB button themes | util | Y — lib/src/theme/groups/button_themes.dart:13 | n/a (static builder) | none | 95 | none |
| InputThemes | lib/src/theme/groups/input_themes.dart | Input decoration, dropdown menu, search bar/view themes | util | Y — lib/src/theme/groups/input_themes.dart:11 | n/a (static builder) | none | 78 | none |
| ListThemes | lib/src/theme/groups/list_themes.dart | ListTile and ExpansionTile theme builders | util | N — lib/src/theme/groups/list_themes.dart:14 `tileColor: Colors.transparent` | n/a (static builder) | none | 39 | hardcoded Colors.: lib/src/theme/groups/list_themes.dart:14 |
| MenuThemes | lib/src/theme/groups/menu_themes.dart | Popup menu, menu and menu bar themes | util | Y — lib/src/theme/groups/menu_themes.dart:11 | n/a (static builder) | none | 39 | none |
| MiscThemes | lib/src/theme/groups/misc_themes.dart | Badge, divider, data table and tooltip themes | util | Y — lib/src/theme/groups/misc_themes.dart:7 | n/a (static builder) | none | 48 | none |
| NavigationThemes | lib/src/theme/groups/navigation_themes.dart | AppBar, nav bar/rail/drawer and tab bar themes | util | Y — lib/src/theme/groups/navigation_themes.dart:7 | n/a (static builder) | none | 101 | none |
| PickerThemes | lib/src/theme/groups/picker_themes.dart | Date picker and time picker themes | util | Y — lib/src/theme/groups/picker_themes.dart:10 | n/a (static builder) | none | 37 | none |
| SelectionThemes | lib/src/theme/groups/selection_themes.dart | Checkbox, radio, switch, slider and progress themes | util | Y — lib/src/theme/groups/selection_themes.dart:7 | n/a (static builder) | none | 63 | none |
| SurfaceThemes | lib/src/theme/groups/surface_themes.dart | Drawer, card, dialog, sheet, snackbar, banner, chip themes | util | Y — lib/src/theme/groups/surface_themes.dart:7 | n/a (static builder) | none | 94 | none |
| FormBottomSheet | lib/src/widgets/bottom_sheet.dart | Modal sheet with title, body and confirm/cancel CTAs | molecule | Y — lib/src/widgets/bottom_sheet.dart:37 | stateless | none | 176 | hardcoded English: lib/src/widgets/bottom_sheet.dart:21 |
| PrimaryButton | lib/src/widgets/buttons.dart | Thin ElevatedButton wrapper taking text and callback | atom | Y (implicit — no color set) | stateless | none | 124 | none |
| AppFilledButton | lib/src/widgets/buttons.dart | Filled button with optional icon and loading spinner | atom | Y (implicit — no color set) | stateless | none | 124 | none |
| AppOutlinedButton | lib/src/widgets/buttons.dart | Outlined button with optional leading icon | atom | Y (implicit — no color set) | stateless | none | 124 | none |
| GhostButton | lib/src/widgets/buttons.dart | TextButton wrapper for low-emphasis actions | atom | Y (implicit — no color set) | stateless | none | 124 | none |
| AppIconButton | lib/src/widgets/buttons.dart | IconButton wrapper with optional tooltip | atom | Y (implicit — no color set) | stateless | none | 124 | none |
| DropdownInput<T> | lib/src/widgets/dropdown_input.dart | Generic labeled dropdown field over value/label pairs | atom | Y (implicit — no color set) | stateless | none | 55 | none |
| LoadingView | lib/src/widgets/feedback.dart | Skeleton-shaped loading placeholder instead of a spinner | molecule | Y — lib/src/widgets/feedback.dart:17 | stateless | skeletonizer ^2.1.3 | 156 | hardcoded English: lib/src/widgets/feedback.dart:30 |
| ErrorView | lib/src/widgets/feedback.dart | Centered error message with optional retry button | molecule | Y (implicit — no color set) | stateless | none | 156 | hardcoded English: lib/src/widgets/feedback.dart:77 |
| EmptyView | lib/src/widgets/feedback.dart | Centered empty state with icon and optional action | molecule | Y (implicit — no color set) | stateless | none | 156 | none |
| StateSwitcher | lib/src/widgets/feedback.dart | Routes LoadState to loading, error, empty or data widget | molecule | Y (implicit — no color set) | stateless | none | 156 | hardcoded English: lib/src/widgets/feedback.dart:148 |
| LoadState (enum) | lib/src/widgets/feedback.dart | Enum of loading, error, empty and data states | state | n/a (enum) | n/a (enum) | none | 156 | none |
| TextInput | lib/src/widgets/inputs.dart | Labeled text field with label/hint/error contract | atom | Y (implicit — no color set) | stateless | none | 138 | none |
| PasswordInput | lib/src/widgets/inputs.dart | Obscured text field with visibility toggle suffix | atom | Y (implicit — no color set) | stateful | none | 138 | hardcoded English: lib/src/widgets/inputs.dart:101 |
| SearchInput | lib/src/widgets/inputs.dart | Material SearchBar with leading search icon | atom | Y (implicit — no color set) | stateless | none | 138 | none |
| PhoneInput | lib/src/widgets/phone_input.dart | Nepal +977 10-digit mobile input with validation | domain: phone | Y (implicit color) but hardcoded fontSize at lib/src/widgets/phone_input.dart:44 | stateless | none | 64 | hardcoded English: lib/src/widgets/phone_input.dart:36,55,58 |
| SectionHeader | lib/src/widgets/section_header.dart | Title row with optional leading icon and action | atom | Y — lib/src/widgets/section_header.dart:17 | stateless | none | 39 | none |
| StatCard | lib/src/widgets/stat_card.dart | Card showing an icon, label and headline value | molecule | Y — lib/src/widgets/stat_card.dart:19 | stateless | none | 47 | none |
| StatusBadge | lib/src/widgets/status_badge.dart | Rounded label badge tinted by semantic tone | atom | Y — lib/src/widgets/status_badge.dart:19 | stateless | none | 64 | none |
| BadgeTone (enum) | lib/src/widgets/status_badge.dart | Primary, success, warning and neutral badge tones | atom | n/a (enum) | n/a (enum) | none | 64 | none |
| Headline | lib/src/widgets/typography.dart | Text rendered with themed headline style | atom | Y — lib/src/widgets/typography.dart:13 | stateless | none | 81 | none |
| HeadlineSize (enum) | lib/src/widgets/typography.dart | Large, medium, small headline size selector | atom | n/a (enum) | n/a (enum) | none | 81 | none |
| AppTitle | lib/src/widgets/typography.dart | Text rendered with themed title style | atom | Y — lib/src/widgets/typography.dart:33 | stateless | none | 81 | none |
| TitleSize (enum) | lib/src/widgets/typography.dart | Large, medium, small title size selector | atom | n/a (enum) | n/a (enum) | none | 81 | none |
| Body | lib/src/widgets/typography.dart | Text rendered with themed body style | atom | Y — lib/src/widgets/typography.dart:53 | stateless | none | 81 | none |
| BodySize (enum) | lib/src/widgets/typography.dart | Large, medium, small body size selector | atom | n/a (enum) | n/a (enum) | none | 81 | none |
| Label | lib/src/widgets/typography.dart | Text rendered with themed label style | atom | Y — lib/src/widgets/typography.dart:73 | stateless | none | 81 | none |
| LabelSize (enum) | lib/src/widgets/typography.dart | Large, medium, small label size selector | atom | n/a (enum) | n/a (enum) | none | 81 | none |

## Notes

- Theme approach: **no ThemeExtension anywhere**; palette-agnostic `ComponentThemes.build({colorScheme, textTheme, brightness, borderRadius, buttonShape})` returns a full M3 `ThemeData` (lib/src/theme/component_themes.dart:42) and `AppTypography.textTheme(colorScheme)` supplies the `TextTheme` (lib/src/theme/typography.dart:9); the app owns the `ColorScheme`. No `AppComponentThemes` class exists — the name is `ComponentThemes` (lib/src/theme/component_themes.dart:21) with 9 internal `groups/*Themes` builders.
- State approach: **no bloc/cubit/ChangeNotifier in the package**; async UI is `LoadState` enum + `StateSwitcher` (lib/src/widgets/feedback.dart:120, lib/src/widgets/feedback.dart:122), and login state is exposed as `ValueNotifier` getters on `LoginAsyncData` (lib/src/auth/login_screen_impl.dart:36). Only 3 stateful widgets exist: `_LoginScreenState` (lib/src/auth/login_screen.dart:45), `_PasswordInputState` (lib/src/widgets/inputs.dart:84), `_PrimaryFocusScopeState` (lib/src/widgets/bottom_sheet.dart:147).
- pubspec dependencies: `dio: ^5.9.2`, `google_sign_in: ^7.2.0`, `skeletonizer: ^2.1.3`, `flutter` (sdk); dev: `flutter_test`, `flutter_lints: ^5.0.0`, `google_sign_in_platform_interface: ^3.1.0`; environment `sdk: ^3.8.0`, `flutter: ">=1.17.0"`; package version 0.8.0.
- Duplication: the four inputs repeat the identical `InputDecoration(labelText/hintText/errorText)` contract — lib/src/widgets/inputs.dart:39, lib/src/widgets/inputs.dart:92, lib/src/widgets/phone_input.dart:35, lib/src/widgets/dropdown_input.dart:39 (dropdown_input.dart:3-5 documents the copy as intentional).
- Duplication: `PrimaryButton` (lib/src/widgets/buttons.dart:3) is a near-subset of `AppFilledButton` (lib/src/widgets/buttons.dart:22); both plus `GhostButton`/`AppIconButton` are one-line Material wrappers with no behavior of their own.
- Duplication: `Headline`/`AppTitle`/`Body`/`Label` are four structurally identical `switch`-on-size text wrappers (lib/src/widgets/typography.dart:5,25,45,65) collapsible into one `AppText(style:)`.
- Bad: hardcoded English despite the "zero hardcoded text" claim (lib/src/auth/login_screen_impl.dart:6) — user-facing messages are baked into `DioApiClient.mapDioException` (lib/src/network/dio_api_client.dart:70-94) with no localization hook, and `StateSwitcher`/`ErrorView`/`PhoneInput` carry fixed strings (lib/src/widgets/feedback.dart:148, lib/src/widgets/feedback.dart:77, lib/src/widgets/phone_input.dart:55).
- Good: correctness guards with rationale comments — cache cleared on account boundary (lib/src/network/dio_api_client.dart:36) and non-GET requests never retried (lib/src/network/retry_interceptor.dart:58). Scan flags: no `print`, no `!` force-unwrap, no `as` cast, no `TODO`/`FIXME`, no deprecated `WillPopScope`/`withOpacity`/`MaterialStateProperty`, no commented-out code in `lib/`.
