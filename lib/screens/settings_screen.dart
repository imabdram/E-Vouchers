import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../spacing.dart';
import '../change_password_screen.dart';
import '../session.dart';
import '../statement_import.dart';
import '../state.dart';
import '../vouchers.dart';
import '../widgets.dart';
import 'statement_import_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.state,
    this.session,
    this.offline = false,
  });

  final AppState state;
  final SessionController? session;
  final bool offline;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _picking = false;

  Future<void> _pickStatement() async {
    if (_picking) return;
    setState(() => _picking = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      const excel = XTypeGroup(
        label: 'Operator statement',
        extensions: ['xls', 'xlsx'],
        mimeTypes: [
          'application/vnd.ms-excel',
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        ],
      );
      final file = await openFile(acceptedTypeGroups: [excel]);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw const StatementParseException('The selected file could not be read.');
      }

      // Read the inbox once more before matching, so every SMS transaction id
      // is available and an old row cannot be imported twice.
      if (!widget.state.denied &&
          await SmsInbox.instance.ensurePermission()) {
        await SmsInbox.instance.sync(userId: widget.state.userId);
        await widget.state.reloadLocal();
      }

      final statement = parseStatement(bytes, fileName: file.name);
      final plan = buildImportPlan(statement, widget.state.vouchers);

      if (!mounted) return;
      final imported = await Navigator.push<int>(
        context,
        MaterialPageRoute(
          builder: (_) => StatementImportScreen(
            plan: plan,
            userId: widget.state.userId,
          ),
        ),
      );

      if (imported != null && mounted) {
        await widget.state.reloadLocal();
        await widget.state.syncNow();
        messenger.showSnackBar(SnackBar(
          content: Text(imported == 1
              ? '1 voucher imported from the statement'
              : '$imported vouchers imported from the statement'),
        ));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(e is StatementParseException
            ? e.message
            : 'Could not read the statement: ${e.toString().replaceFirst('Exception: ', '')}'),
      ));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _openAccount() async {
    final session = widget.session;
    if (session == null) return;
    final user = session.user;
    if (user == null) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.section, AppSpace.card, AppSpace.section, AppSpace.section),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.brandSoft,
                  child: Text(
                    user.username.substring(0, 1).toUpperCase(),
                    style: const TextStyle(
                      fontSize: 19,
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
                        user.username,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.role,
                        style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                Pill(
                  text: session.offline ? 'OFFLINE' : 'SYNCED',
                  color: session.offline ? AppColors.gold : AppColors.green,
                ),
              ],
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_reset_rounded),
              title: const Text('Change password'),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChangePasswordScreen(
                      session: session,
                      forced: false,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout_rounded, color: AppColors.brand),
              title: const Text('Sign out', style: TextStyle(color: AppColors.brand)),
              onTap: () {
                Navigator.pop(sheetContext);
                session.logout();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.session?.user;
    final checked = widget.state.checkedAt;
    final lastScan = checked == null ? 'not yet' : formatTime(checked);

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        PageHeader(
          eyebrow: 'Settings',
          title: 'App settings',
          subtitle: widget.offline
              ? 'SMS access, statement import and about'
              : 'SMS access, statement import and account',
        ),
        const SizedBox(height: 16),

        if (!widget.offline && widget.session != null) ...[
          // Account
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
            child: CardSurface(
              padding: EdgeInsets.zero,
              onTap: _openAccount,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: CircleAvatar(
                  radius: 21,
                  backgroundColor: AppColors.brandSoft,
                  child: Text(
                    (user?.username.isNotEmpty ?? false)
                        ? user!.username.substring(0, 1).toUpperCase()
                        : '?',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.brand,
                    ),
                  ),
                ),
                title: Text(
                  user?.username ?? 'Account',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: Text(
                  widget.session!.offline ? 'Offline · local records only' : 'Signed in',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        // SMS access
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: CardSurface(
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
                        color: (widget.state.denied ? AppColors.goldSoft : AppColors.greenSoft),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        widget.state.denied ? Icons.sms_failed_outlined : Icons.check_rounded,
                        size: 18,
                        color: widget.state.denied ? AppColors.gold : AppColors.green,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('SMS access',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                          Text(
                            widget.state.denied
                                ? 'Not granted · tap to ask again'
                                : 'Granted · last scan $lastScan',
                            style: const TextStyle(fontSize: 11, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.ink,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: widget.state.loading ? null : () => widget.state.refresh(),
                  child: const Text('Scan inbox now'),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Reads every 913 message, old and new.',
                  style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Statement import
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: CardSurface(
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
                      child: const Icon(Icons.upload_file_rounded,
                          size: 18, color: AppColors.brand),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Import operator statement',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                          Text(
                            'Fill vouchers missing from SMS',
                            style: TextStyle(fontSize: 11, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                const Text(
                  'Choose the .xls / .xlsx "Airtime Account for Agent" export. '
                  'Rows already received by SMS are not added again.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted, height: 1.35),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    minimumSize: const Size.fromHeight(44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _picking ? null : _pickStatement,
                  child: _picking
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Choose statement file'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Counting rules
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: CardSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('What is counted',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                for (final rule in const [
                  'Only received e-vouchers from 913',
                  'Only "Amount is \$+..." is summed',
                  'Commission and balance are ignored',
                  'Statement gaps filled on import',
                  'No customer ranking or sales',
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      children: [
                        const Icon(Icons.check_rounded,
                            size: 13, color: AppColors.green),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(rule,
                              style: const TextStyle(
                                  fontSize: 12, color: AppColors.inkSoft)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 3),
                const Text(
                  'The sender is shown as "You". The original SMS and sender are kept internally.',
                  style: TextStyle(fontSize: 10.5, color: AppColors.muted, height: 1.35),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // About
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.section),
          child: CardSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('About',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  widget.offline
                      ? 'E-Vouchers 1.0.0 · Offline edition'
                      : 'E-Vouchers 1.0.0',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                const Text('com.evouchers.app · offline-first · no customer profiles',
                    style: TextStyle(fontSize: 11, color: AppColors.muted)),
                if (widget.state.syncError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Sync: ${widget.state.syncError}',
                    style: const TextStyle(fontSize: 11, color: AppColors.gold),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
