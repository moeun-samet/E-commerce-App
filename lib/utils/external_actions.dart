import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> callPhoneNumber(BuildContext context, String phoneNumber) async {
  final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) {
    _showActionError(context, 'មិនមានលេខទូរស័ព្ទសម្រាប់ហៅទេ។');
    return;
  }

  final internationalPrefix = phoneNumber.trimLeft().startsWith('+') ? '+' : '';
  final uri = Uri(scheme: 'tel', path: '$internationalPrefix$digits');
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      _showActionError(context, 'មិនអាចបើកកម្មវិធីទូរស័ព្ទបានទេ។');
    }
  } catch (error) {
    if (context.mounted) {
      _showActionError(context, 'បើកការហៅមិនបាន៖ $error');
    }
  }
}

Future<void> openDeliveryMap(
  BuildContext context, {
  required double latitude,
  required double longitude,
}) async {
  if (!latitude.isFinite ||
      !longitude.isFinite ||
      latitude < -90 ||
      latitude > 90 ||
      longitude < -180 ||
      longitude > 180) {
    _showActionError(context, 'កូអរដោនេទីតាំងមិនត្រឹមត្រូវទេ។');
    return;
  }

  final uri = Uri.https(
    'www.google.com',
    '/maps/dir/',
    {
      'api': '1',
      'destination': '$latitude,$longitude',
      'travelmode': 'driving',
    },
  );
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      _showActionError(context, 'មិនអាចបើកផែនទីបានទេ។');
    }
  } catch (error) {
    if (context.mounted) {
      _showActionError(context, 'បើកផែនទីមិនបាន៖ $error');
    }
  }
}

Future<void> openDeliveryAddressMap(
  BuildContext context,
  String address,
) async {
  final trimmed = address.trim();
  if (trimmed.isEmpty) {
    _showActionError(context, 'មិនមានអាសយដ្ឋានសម្រាប់បើកផែនទីទេ។');
    return;
  }

  final uri = Uri.https(
    'www.google.com',
    '/maps/search/',
    {
      'api': '1',
      'query': trimmed,
    },
  );
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      _showActionError(context, 'មិនអាចបើកផែនទីបានទេ។');
    }
  } catch (error) {
    if (context.mounted) {
      _showActionError(context, 'បើកផែនទីមិនបាន៖ $error');
    }
  }
}

void _showActionError(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );
}
