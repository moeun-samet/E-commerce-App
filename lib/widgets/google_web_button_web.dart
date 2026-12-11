import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

Widget buildWebGoogleSignInButton({bool isDark = false}) {
  return Center(
    child: web.renderButton(
      configuration: web.GSIButtonConfiguration(
        type: web.GSIButtonType.standard,
        theme: isDark
            ? web.GSIButtonTheme.filledBlack
            : web.GSIButtonTheme.outline,
        size: web.GSIButtonSize.large,
        shape: web.GSIButtonShape.pill,
        text: web.GSIButtonText.continueWith,
        logoAlignment: web.GSIButtonLogoAlignment.left,
        minimumWidth: 320,
      ),
    ),
  );
}
