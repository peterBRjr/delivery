import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/supabase_service.dart';
import '../state/cart_controller.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class BalcaoScreen extends StatefulWidget {
  const BalcaoScreen({
    super.key,
    required this.estabelecimento,
    required this.service,
    required this.cart,
  });

  final Estabelecimento estabelecimento;
  final SupabaseService service;
  final CartController cart;

  @override
  State<BalcaoScreen> createState() => _BalcaoScreenState();
}

class _BalcaoScreenState extends State<BalcaoScreen> {
  final TextEditingController _identController = TextEditingController();
  final TextEditingController _obsController = TextEditingController();

  List<Produto> _produtos = const [];
  String _categoriaSelecionada = 'Todos';
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _carregarProdutos();
  }

  @override
  void dispose() {
    _identController.dispose();
    _obsController.dispose();
    super.dispose();
  }

  Future<void> _carregarProdutos() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await widget.service.listarProdutos(
        widget.estabelecimento.id,
      );
      if (!mounted) return;
      setState(() {
        _produtos = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erro ao carregar cardápio: $e';
        _loading = false;
      });
    }
  }

  List<String> get _categorias {
    final cats = <String>{};
    for (final p in _produtos) {
      cats.add(p.categoria);
    }
    return ['Todos', ...cats];
  }

  List<Produto> get _produtosFiltrados {
    if (_categoriaSelecionada == 'Todos') return _produtos;
    return _produtos
        .where((p) => p.categoria == _categoriaSelecionada)
        .toList();
  }

  Future<void> _enviarPedido({VoidCallback? onSent}) async {
    if (widget.cart.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      final pedido = await widget.service.criarPedido(
        itens: widget.cart.items,
        formaPagamento: widget.cart.formaPagamento,
        identificacao: _identController.text,
        observacao: _obsController.text,
      );
      if (!mounted) return;
      widget.cart.clear();
      _identController.clear();
      _obsController.clear();
      onSent?.call();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.success,
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pedido ${formatNumeroPedido(pedido.numeroDiario)} enviado '
                  'para a cozinha (${formatBrl(pedido.total)})!',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.danger,
          content: Text('Erro ao enviar pedido: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _abrirCarrinhoModal() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  Expanded(
                    child: _buildCartPanel(
                      scrollController: scrollController,
                      onSent: () => Navigator.of(ctx).pop(),
                      showHeaderClose: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Color _categoryColor(String categoria) {
    switch (categoria.toLowerCase()) {
      case 'lanches':
        return const Color(0xFFEA580C);
      case 'porções':
      case 'porcoes':
        return const Color(0xFFD97706);
      case 'bebidas':
        return const Color(0xFF0284C7);
      case 'sobremesas':
        return const Color(0xFFDB2777);
      default:
        return const Color(0xFF475569);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 720;

        if (isWide) {
          return Row(
            children: [
              Expanded(child: _buildCatalogArea(isWide: true)),
              Container(width: 1, color: AppColors.border),
              SizedBox(
                width: constraints.maxWidth >= 1100 ? 380 : 340,
                child: ColoredBox(
                  color: AppColors.surface,
                  child: _buildCartPanel(),
                ),
              ),
            ],
          );
        }

        return Stack(
          children: [
            _buildCatalogArea(isWide: false),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: ListenableBuilder(
                listenable: widget.cart,
                builder: (context, _) {
                  if (widget.cart.isEmpty) return const SizedBox.shrink();
                  return SafeArea(
                    top: false,
                    child: Material(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                      elevation: 6,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: _abrirCarrinhoModal,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${widget.cart.totalQuantidade}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Ver pedido e enviar',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                formatBrl(widget.cart.totalValor),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCatalogArea({required bool isWide}) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: AppColors.danger,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _carregarProdutos,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Recarregar cardápio'),
              ),
            ],
          ),
        ),
      );
    }

    if (_produtos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.restaurant_menu_rounded,
                size: 48,
                color: AppColors.textMuted,
              ),
              const SizedBox(height: 12),
              const Text(
                'Nenhum produto ativo cadastrado.',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Execute o seed no Supabase ou cadastre produtos na tabela public.produtos.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _carregarProdutos,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Atualizar'),
              ),
            ],
          ),
        ),
      );
    }

    final filtrados = _produtosFiltrados;
    final categorias = _categorias;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra de filtros por categoria (em memoria — zero query extra)
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final cat in categorias) ...[
                        ChoiceChip(
                          label: Text(cat),
                          selected: _categoriaSelecionada == cat,
                          showCheckmark: false,
                          onSelected: (_) => setState(
                            () => _categoriaSelecionada = cat,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Atualizar cardápio',
                onPressed: _carregarProdutos,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        Expanded(
          child: ListenableBuilder(
            listenable: widget.cart,
            builder: (context, _) {
              return GridView.builder(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  isWide ? 24 : 96,
                ),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 230,
                  mainAxisExtent: 122,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: filtrados.length,
                itemBuilder: (context, index) {
                  final produto = filtrados[index];
                  final qty = widget.cart.quantidadeDe(produto.id);
                  final catColor = _categoryColor(produto.categoria);

                  return Material(
                    color: qty > 0 ? AppColors.primarySoft : AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => widget.cart.add(produto),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: qty > 0
                                ? AppColors.primary
                                : AppColors.border,
                            width: qty > 0 ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: catColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    produto.categoria.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                      color: catColor,
                                    ),
                                  ),
                                ),
                                if (qty > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${qty}x',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: Text(
                                produto.nome,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  formatBrl(produto.preco),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                                const Icon(
                                  Icons.add_circle_rounded,
                                  color: AppColors.primary,
                                  size: 24,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCartPanel({
    ScrollController? scrollController,
    VoidCallback? onSent,
    VoidCallback? showHeaderClose,
  }) {
    return ListenableBuilder(
      listenable: widget.cart,
      builder: (context, _) {
        final cart = widget.cart;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.shopping_bag_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pedido (${cart.totalQuantidade})',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (!cart.isEmpty)
                    TextButton(
                      onPressed: _sending ? null : cart.clear,
                      child: const Text('Limpar'),
                    ),
                  if (showHeaderClose != null)
                    IconButton(
                      onPressed: showHeaderClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: cart.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.touch_app_rounded,
                              size: 42,
                              color: AppColors.textMuted,
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Toque nos produtos para montar o pedido',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final item in cart.items) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.produto.nome,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        formatBrl(item.subtotal),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton.filledTonal(
                                  onPressed: () =>
                                      cart.decrement(item.produto.id),
                                  icon: const Icon(Icons.remove_rounded),
                                  visualDensity: VisualDensity.compact,
                                ),
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '${item.quantidade}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                IconButton.filled(
                                  onPressed: () => cart.add(item.produto),
                                  icon: const Icon(Icons.add_rounded),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        const SizedBox(height: 8),
                        TextField(
                          controller: _identController,
                          onChanged: cart.setIdentificacao,
                          decoration: const InputDecoration(
                            labelText: 'Cliente ou Mesa (opcional)',
                            hintText: 'Ex.: Mesa 04 / Maria',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _obsController,
                          onChanged: cart.setObservacao,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Observação (opcional)',
                            hintText: 'Ex.: Sem cebola, molho à parte',
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Forma de pagamento',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final forma in FormaPagamento.values)
                              ChoiceChip(
                                avatar: Icon(
                                  forma.icon,
                                  size: 16,
                                  color: cart.formaPagamento == forma
                                      ? Colors.white
                                      : AppColors.textSecondary,
                                ),
                                label: Text(forma.label),
                                selected: cart.formaPagamento == forma,
                                showCheckmark: false,
                                onSelected: (_) =>
                                    cart.setFormaPagamento(forma),
                              ),
                          ],
                        ),
                      ],
                    ),
            ),
            const Divider(height: 1, color: AppColors.border),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          formatBrl(cart.totalValor),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        backgroundColor: AppColors.success,
                      ),
                      onPressed: (cart.isEmpty || _sending)
                          ? null
                          : () => _enviarPedido(onSent: onSent),
                      icon: _sending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                        _sending ? 'Enviando...' : 'Enviar para Cozinha',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
