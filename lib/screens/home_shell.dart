import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/sound_service.dart';
import '../services/supabase_service.dart';
import '../state/cart_controller.dart';
import '../state/session_controller.dart';
import '../theme/app_theme.dart';
import 'balcao_screen.dart';
import 'cozinha_screen.dart';
import 'fechamento_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.estabelecimento,
    required this.session,
    required this.service,
  });

  final Estabelecimento estabelecimento;
  final SessionController session;
  final SupabaseService service;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  final CartController _cart = CartController();
  final SoundService _sound = SoundService();

  // Mantem apenas as abas ja visitadas em memoria (lazy mount)
  final Set<int> _mountedTabs = {0};

  @override
  void dispose() {
    _cart.dispose();
    _sound.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() {
      _selectedIndex = index;
      _mountedTabs.add(index);
    });
  }

  Future<void> _confirmSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair da conta?'),
        content: const Text(
          'Você precisará informar e-mail e senha para entrar novamente.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.session.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;

        return Scaffold(
          appBar: AppBar(
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: AppColors.border),
            ),
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.room_service_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    widget.estabelecimento.nome,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              if (isWide) ...[
                _TopTabButton(
                  label: 'Balcão',
                  icon: Icons.point_of_sale_rounded,
                  selected: _selectedIndex == 0,
                  onTap: () => _selectTab(0),
                ),
                const SizedBox(width: 6),
                _TopTabButton(
                  label: 'Cozinha',
                  icon: Icons.soup_kitchen_rounded,
                  selected: _selectedIndex == 1,
                  onTap: () => _selectTab(1),
                ),
                const SizedBox(width: 6),
                _TopTabButton(
                  label: 'Fechamento',
                  icon: Icons.bar_chart_rounded,
                  selected: _selectedIndex == 2,
                  onTap: () => _selectTab(2),
                ),
                const SizedBox(width: 10),
                Container(width: 1, height: 24, color: AppColors.border),
              ],
              IconButton(
                tooltip: 'Sair',
                onPressed: _confirmSignOut,
                icon: const Icon(Icons.logout_rounded),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              BalcaoScreen(
                estabelecimento: widget.estabelecimento,
                service: widget.service,
                cart: _cart,
              ),
              _mountedTabs.contains(1)
                  ? CozinhaScreen(
                      estabelecimento: widget.estabelecimento,
                      service: widget.service,
                      sound: _sound,
                    )
                  : const SizedBox.shrink(),
              _mountedTabs.contains(2)
                  ? FechamentoScreen(
                      estabelecimento: widget.estabelecimento,
                      service: widget.service,
                    )
                  : const SizedBox.shrink(),
            ],
          ),
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectTab,
                  backgroundColor: AppColors.surface,
                  indicatorColor: AppColors.primarySoft,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.point_of_sale_outlined),
                      selectedIcon: Icon(
                        Icons.point_of_sale_rounded,
                        color: AppColors.primary,
                      ),
                      label: 'Balcão',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.soup_kitchen_outlined),
                      selectedIcon: Icon(
                        Icons.soup_kitchen_rounded,
                        color: AppColors.primary,
                      ),
                      label: 'Cozinha',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.bar_chart_outlined),
                      selectedIcon: Icon(
                        Icons.bar_chart_rounded,
                        color: AppColors.primary,
                      ),
                      label: 'Fechamento',
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _TopTabButton extends StatelessWidget {
  const _TopTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

