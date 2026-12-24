# Password

A password field guarded by a padlock. It covers its eyes while you type, and peeps through its paws when you stop.

## Use

```dart
PeekingPassword(
  controller: password,
  onSubmitted: (_) => logIn(),
  errorText: wrong ? 'That is not it. Try again' : null,
  unlocked: loggedIn,
)
```

## Rules

- The field is Flutter's own `TextField`, so the keyboard, paste, password managers and screen readers all work. Keep it that way.
- When `errorText` appears, the field shakes and the padlock is sad.
- `unlocked: true` springs the shackle open.
- Use `autofillHints: const [AutofillHints.newPassword]` when someone makes an account.
- Without a `controller` it makes and frees its own.
- It checks nothing and keeps nothing. Whether the password is right is for the app to say.
- `showLabel` and `hideLabel` name the eye button for screen readers.

## Code and tests

`lib/src/peeking_password.dart`. Tests: `test/widgets_test.dart`.
