import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../spacing.dart';
import '../change_password_screen.dart';
import '../session.dart';

const String appVersion = '1.0.0';
const String supportPhone1 = '0717102026';
const String supportPhone2 = '0716408296';

/// The slide-in side panel: who is signed in, app information, contact numbers
/// and sign out. Replaces the former Settings tab.
class AppMenuDrawer extends StatelessWidget {
  const AppMenuDrawer({
    super.key,
    this.session,
    this.offline = false,
  });

  final SessionController? session;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final user = session?.user;
    final name = user?.username ?? 'Local user';
    final initial = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();

    return Drawer(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---------------------------------------------------------- user
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.section, AppSpace.section, AppSpace.section, AppSpace.card),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.brandSoft,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brand,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          offline
                              ? 'Offline edition'
                              : (session?.offline ?? false
                                  ? 'Offline · syncing later'
                                  : 'Signed in'),
                          style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                children: [
                  if (session != null && !offline) ...[
                    _MenuTile(
                      icon: Icons.lock_reset_rounded,
                      title: 'Change password',
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChangePasswordScreen(
                              session: session!,
                              forced: false,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                  ],

                  // ------------------------------------------------- about
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
                    child: Text('ABOUT', style: AppText.label),
                  ),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.brandSoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'E',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brand,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'E-Vouchers',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              'v$appVersion',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'E-voucher totals read from the 913 SMS on this phone.',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Icon(Icons.call_outlined,
                                size: 15, color: AppColors.brand),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Contact',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  SelectableText(
                                    '$supportPhone1  /  $supportPhone2',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ------------------------------------------------- offline note
            if (offline)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.section, 12, 20, 18),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.cloud_off_rounded, size: 17, color: AppColors.muted),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Offline edition — no account and no server. '
                          'Everything stays on this phone.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.35,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.section, 12, 20, 18),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.brand,
                      side: const BorderSide(color: AppColors.brandSoftDarker),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      session?.logout();
                    },
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text(
                      'Log out',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(icon, size: 20, color: AppColors.inkSoft),
      title: Text(title, style: const TextStyle(fontSize: 13.5)),
      trailing: const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.muted),
      onTap: onTap,
    );
  }
}
