import 'package:flutter/material.dart';
import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';

class ServerStatusPill extends StatefulWidget {
  final bool fullWidth;

  const ServerStatusPill({
    super.key,
    this.fullWidth = false,
  });

  @override
  State<ServerStatusPill> createState() => _ServerStatusPillState();
}

class _ServerStatusPillState extends State<ServerStatusPill> {
  bool _isChecking = false;
  bool? _isOnline;

  @override
  void initState() {
    super.initState();
    checkAndWakeServer();
  }

  Future<void> checkAndWakeServer() async {
    if (_isChecking) return;
    setState(() => _isChecking = true);
    try {
      await ApiClient().checkServerConnection(ApiConstants.baseUrl);
      if (mounted) {
        setState(() {
          _isOnline = true;
          _isChecking = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isOnline = false;
          _isChecking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = _isChecking
        ? const Color(0xFFFEF3C7)
        : _isOnline == true
            ? const Color(0xFFD1FAE5)
            : const Color(0xFFFFE4E6);
    final fgColor = _isChecking
        ? const Color(0xFFD97706)
        : _isOnline == true
            ? const Color(0xFF059669)
            : const Color(0xFFE11D48);
    final label = _isChecking
        ? 'កំពុងដាស់ Server...'
        : _isOnline == true
            ? 'Server បើកហើយ (Online)'
            : 'Server កំពុងដេក • ចុចដើម្បីដាស់';

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _isChecking ? null : checkAndWakeServer,
      child: Container(
        width: widget.fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor.withValues(alpha: 0.80),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.92),
            width: 1.1,
          ),
        ),
        child: Row(
          mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: widget.fullWidth
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            if (_isChecking)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: fgColor,
                ),
              )
            else
              Icon(
                _isOnline == true
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                size: 14,
                color: fgColor,
              ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
