import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/message_model.dart';

/// 温和克制的连接状态提示条，仅在实时长连接非 connected 时展示。
class ChatConnectionBanner extends StatelessWidget {
  const ChatConnectionBanner({
    super.key,
    required this.state,
    this.reconnecting = false,
  });

  final WsConnectionState state;
  final bool reconnecting;

  @override
  Widget build(BuildContext context) {
    if (state == WsConnectionState.connected) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final label = state == WsConnectionState.connecting
        ? (reconnecting ? '正在重新连接消息服务…' : '正在连接消息服务…')
        : '消息连接已断开，发送将自动切换为网络兜底';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            if (state == WsConnectionState.connecting)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: theme.colorScheme.primary,
                ),
              )
            else
              Icon(
                Icons.wifi_off_rounded,
                size: 14,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
