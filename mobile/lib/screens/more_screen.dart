import 'package:material_ui/material_ui.dart';

import '../services/api_client.dart';
import '../services/auth_service.dart';
import 'profile_screen.dart';
import '../theme/app_theme.dart';
import '../widgets/report_widgets.dart';

/// Last tab: account, User Testing, how results are sorted, about, sign out.
class MoreScreen extends StatelessWidget {
  const MoreScreen({
    super.key,
    required this.api,
    required this.user,
    required this.onOpenFeedback,
    required this.onSignOut,
  });

  final ApiClient api;
  final AppUser user;
  final VoidCallback onOpenFeedback;
  final VoidCallback onSignOut;

  void _openProfile(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProfileScreen(api: api)));

  void _showAbout(BuildContext context) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('About SideEffect Tracker'),
          content: const Text(
            'An educational prototype made by students. It is not medical advice and '
            'cannot diagnose anything.\n\n'
            'Side-effect data: SIDER 4.1, OnSIDES and openFDA. Your descriptions are read by '
            'Gemini AI and can be wrong. Never stop or change a medicine without asking '
            'your doctor or pharmacist. In an emergency call 112.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _openProfile(context),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.tealSoft,
                    child: Text(user.initials,
                        style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: text.titleMedium),
                        Text(user.isDemo ? 'Demo Mode (sample data)' : user.email,
                            style: text.bodySmall?.copyWith(color: AppColors.muted)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.muted),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 20),
          _group([
            _item(context, Icons.person_outline, 'My Profile', 'Age, allergies, chronic conditions',
                () => _openProfile(context)),
          ]),
          const SizedBox(height: 20),
          _group([
            _item(context, Icons.rate_review_outlined, 'User Testing',
                '3 timed tasks, round 1 vs round 2', onOpenFeedback),
            _item(context, Icons.rule, 'How results are sorted', 'Serious, common, rare, unknown',
                () => showAlertRulesDialog(context)),
            _item(context, Icons.info_outline, 'About this app', 'Data sources and limits',
                () => _showAbout(context)),
          ]),
          const SizedBox(height: 20),
          _group([
            _item(
                context, Icons.logout, user.isDemo ? 'Exit Demo Mode' : 'Sign out', null, onSignOut,
                color: AppColors.serious),
          ]),
          const SizedBox(height: 20),
          Text('Not medical advice. In an emergency call 112.',
              textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: AppColors.muted)),
        ],
      ),
    );
  }

  Widget _group(List<Widget> items) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 64),
            items[i],
          ],
        ]),
      );

  Widget _item(
          BuildContext context, IconData icon, String title, String? subtitle, VoidCallback onTap,
          {Color color = AppColors.teal}) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: IconTile(icon, size: 38, color: color, background: color.withValues(alpha: 0.14)),
        title: Text(title,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: color == AppColors.teal ? AppColors.ink : color)),
        subtitle: subtitle == null
            ? null
            : Text(subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted)),
        trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
        onTap: onTap,
      );
}
