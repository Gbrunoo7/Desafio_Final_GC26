import 'tactile_button.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'top_notification.dart';

Future<void> showUserMenuOverlay(
  BuildContext context, {
  required int likedCount,
  required int rejectedCount,
  required int historyCount,
  required VoidCallback onOpenHistory,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar menu',
    barrierColor: Colors.black38,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return _UserMenuPanel(
        likedCount: likedCount,
        rejectedCount: rejectedCount,
        historyCount: historyCount,
        onClose: () => Navigator.of(dialogContext).pop(),
        onOpenHistory: () {
          Navigator.of(dialogContext).pop();
          onOpenHistory();
        },
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

Future<bool> showTopCancelWarningOverlay(BuildContext context) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar aviso',
    barrierColor: Colors.black45,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return Material(
        color: Colors.white,
        elevation: 8,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(24),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.amber.shade800,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Encerrar planejamento?',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar aviso',
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Você vai encerrar esta interação e voltar para a tela inicial. As escolhas feitas agora serão descartadas.',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.mutedInk,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TactileOutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: const Text('Continuar aqui'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TactileButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade800,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: const Text('Voltar pra home'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return Align(
        alignment: Alignment.bottomCenter,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, 1.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result ?? false;
}

Future<bool> showReplaceActiveItineraryOverlay(BuildContext context) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar aviso',
    barrierColor: Colors.black45,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (dialogContext, animation, secondaryAnimation) {
      return Material(
        color: Colors.white,
        elevation: 8,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(24),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.amber.shade800,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Você já tem um Itinerário em andamento, deseja substituir o atual?',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                          height: 1.25,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar aviso',
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ao confirmar, o novo passeio substituirá o itinerário atual (o anterior continuará salvo em Meus roteiros).',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.mutedInk,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TactileOutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: const Text('Não'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TactileButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade800,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: const Text('Sim'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return Align(
        alignment: Alignment.bottomCenter,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.0, 1.0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result ?? false;
}

class _UserMenuPanel extends StatelessWidget {
  const _UserMenuPanel({
    required this.likedCount,
    required this.rejectedCount,
    required this.historyCount,
    required this.onClose,
    required this.onOpenHistory,
  });

  final int likedCount;
  final int rejectedCount;
  final int historyCount;
  final VoidCallback onClose;
  final VoidCallback onOpenHistory;

  void _showSoonMessage(BuildContext context, String label) {
    showTopNotification(context, '$label disponível em breve.');
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.background,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
              child: Row(
                children: [
                  const Text(
                    'nome.ai',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Fechar menu',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, size: 26),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppTheme.primary.withValues(alpha: 0.14),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      size: 28,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Perfil de usuário',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Modo visitante (sem login)',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppTheme.cardBorder),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _MenuOptionTile(
                      icon: Icons.history_rounded,
                      title: 'Meus roteiros',
                      subtitle: historyCount > 0
                          ? '$historyCount roteiro(s) salvo(s) no aparelho'
                          : 'Acompanhe e avalie seus passeios',
                      onTap: onOpenHistory,
                    ),
                    _MenuOptionTile(
                      icon: Icons.favorite_border_rounded,
                      title: 'Mapear meus gostos',
                      subtitle: (likedCount + rejectedCount) > 0
                          ? '$likedCount gostei • $rejectedCount não gostei salvos'
                          : 'Personalize o que você mais curte',
                      onTap: () =>
                          _showSoonMessage(context, 'Mapear meus gostos'),
                    ),
                    _MenuOptionTile(
                      icon: Icons.tune_rounded,
                      title: 'Preferências',
                      onTap: () => _showSoonMessage(context, 'Preferências'),
                    ),
                    _MenuOptionTile(
                      icon: Icons.notifications_none_rounded,
                      title: 'Notificações',
                      onTap: () => _showSoonMessage(context, 'Notificações'),
                    ),
                    _MenuOptionTile(
                      icon: Icons.help_outline_rounded,
                      title: 'Ajuda & Feedback',
                      onTap: () =>
                          _showSoonMessage(context, 'Ajuda & Feedback'),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    TextButton(
                      onPressed: () =>
                          _showSoonMessage(context, 'Política de Privacidade'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.mutedInk,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text(
                        'Política de Privacidade',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                    const Text(
                      '-',
                      style: TextStyle(color: AppTheme.mutedInk),
                    ),
                    TextButton(
                      onPressed: () =>
                          _showSoonMessage(context, 'Termos de serviço'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.mutedInk,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text(
                        'Termos de serviço',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuOptionTile extends StatelessWidget {
  const _MenuOptionTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 2),
      leading: Icon(icon, color: AppTheme.ink, size: 22),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.ink,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppTheme.mutedInk,
              ),
            )
          : null,
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppTheme.mutedInk,
      ),
      onTap: onTap,
    );
  }
}
