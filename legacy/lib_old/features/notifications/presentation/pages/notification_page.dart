import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/services/localization_service.dart';

class NotificationPage extends StatelessWidget {
  const NotificationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = LocalizationService.instance;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.translate('Notifications')),
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: FirebaseService.instance.getNotificationsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final notifications = snapshot.data ?? [];
          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 64, color: isDark ? Colors.white24 : Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text(
                    loc.translate('All caught up! No notifications yet. 🤫'),
                    style: TextStyle(color: isDark ? Colors.white60 : Colors.black87),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, idx) {
              final notif = notifications[idx];

              // Pick icon based on type
              IconData icon = Icons.notifications_none_rounded;
              Color color = AppTheme.primarySkyBlue;

              if (notif.type == 'like') {
                icon = Icons.favorite_rounded;
                color = Colors.red;
              } else if (notif.type == 'poll') {
                icon = Icons.poll_rounded;
                color = AppTheme.secondaryLightGreen;
              } else if (notif.type == 'message') {
                icon = Icons.forum_rounded;
                color = AppTheme.primarySkyBlue;
              } else if (notif.type == 'announcement') {
                icon = Icons.announcement_rounded;
                color = Colors.orange;
              } else if (notif.type == 'friend_request') {
                icon = Icons.person_add_rounded;
                color = AppTheme.secondaryLightGreen;
              }

              return Card(
                color: notif.isRead 
                    ? (isDark ? theme.colorScheme.surface : AppTheme.surfaceCard)
                    : (isDark ? Colors.grey[850] : Colors.white),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: notif.isRead ? Colors.transparent : AppTheme.primarySkyBlue.withOpacity(0.3),
                    width: 1.5,
                  ),
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color),
                  ),
                  title: Text(
                    notif.title,
                    style: TextStyle(fontWeight: notif.isRead ? FontWeight.normal : FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(notif.body),
                      const SizedBox(height: 4),
                      Text(
                        DateFormat.yMMMd().add_jm().format(notif.createdAt),
                        style: TextStyle(fontSize: 10, color: isDark ? Colors.white60 : AppTheme.textSecondary),
                      ),
                    ],
                  ),
                  onTap: () {
                    FirebaseService.instance.markNotificationAsRead(notif.id);
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
