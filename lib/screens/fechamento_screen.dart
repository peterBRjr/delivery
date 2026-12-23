import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class FechamentoScreen extends StatefulWidget {
  const FechamentoScreen({
    super.key,
    required this.estabelecimento,
    required this.service,
  });

  final Estabelecimento estabelecimento;
  final SupabaseService service;

  @override
  State<FechamentoScreen> createState() => _FechamentoScreenState();
}

class _FechamentoScreenState extends State<FechamentoScreen> {
  late DateTime _dataSelecionada;
  FechamentoResumo? _resumo;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _dataSelecionada = hojeBrasil();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final resumo = await widget.service.carregarFechamentoDoDia(
        estabelecimentoId: widget.estabelecimento.id,
        data: _dataSelecionada,
      );
      if (!mounted) return;
      setState(() {
        _resumo = resumo;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Erro ao carregar fechamento: $e';
        _loading = false;
      });
    }
  }

  void _mudarDia(int delta) {
    setState(() {
      _dataSelecionada = _dataSelecionada.add(Duration(days: delta));
    });
    _carregar();
  }

  Future<void> _escolherData() async {
    final hoje = hojeBrasil();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dataSelecionada.isAfter(hoje) ? hoje : _dataSelecionada,
      firstDate: hoje.subtract(const Duration(days: 365)),
      lastDate: hoje,
      helpText: 'Selecione o dia do fechamento',
    );
    if (picked == null) return;
    setState(() => _dataSelecionada = DateTime(picked.year, picked.month, picked.day));
    await _carregar();
  }

  bool get _isHoje =>
      formatIsoDate(_dataSelecionada) == formatIsoDate(hojeBrasil());

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Dia anterior',
                onPressed: () => _mudarDia(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _escolherData,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatDateBr(_dataSelecionada),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (_isHoje) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Hoje',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Próximo dia',
                onPressed: _isHoje ? null : () => _mudarDia(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              IconButton(
                tooltip: 'Atualizar fechamento',
                onPressed: _carregar,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        Expanded(child: _buildBody()),
      ],
    );
  }

  Widget _buildBody() {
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
                Icons.error_outline_rounded,
                size: 46,
                color: AppColors.danger,
              ),
              const SizedBox(height: 10),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _carregar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    final resumo = _resumo!;
    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildKpis(resumo),
                  if (resumo.quantidadeCancelados > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${resumo.quantidadeCancelados} pedido(s) cancelado(s) '
                      'desconsiderado(s) no faturamento.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 720;
                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildPagamentosCard(resumo)),
                            const SizedBox(width: 16),
                            Expanded(child: _buildTopProdutosCard(resumo)),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          _buildPagamentosCard(resumo),
                          const SizedBox(height: 16),
                          _buildTopProdutosCard(resumo),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _buildListaPedidosCard(resumo),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpis(FechamentoResumo resumo) {
    final cards = [
      _KpiCard(
        label: 'Faturamento Total',
        value: formatBrl(resumo.faturamentoTotal),
        icon: Icons.attach_money_rounded,
        accent: AppColors.success,
      ),
      _KpiCard(
        label: 'Pedidos',
        value: '${resumo.quantidadePedidos}',
        icon: Icons.receipt_long_rounded,
        accent: AppColors.primary,
      ),
      _KpiCard(
        label: 'Ticket Médio',
        value: formatBrl(resumo.ticketMedio),
        icon: Icons.trending_up_rounded,
        accent: AppColors.info,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return Column(
          children: [
            cards[0],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: cards[1]),
                const SizedBox(width: 10),
                Expanded(child: cards[2]),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildPagamentosCard(FechamentoResumo resumo) {
    final maxTotal = resumo.faturamentoTotal <= 0
        ? 1.0
        : resumo.faturamentoTotal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Por Forma de Pagamento',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            for (final pag in resumo.porPagamento) ...[
              Row(
                children: [
                  Icon(
                    pag.forma.icon,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${pag.forma.label} (${pag.quantidadePedidos})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    formatBrl(pag.total),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (pag.total / maxTotal).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: AppColors.background,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopProdutosCard(FechamentoResumo resumo) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Top 5 Itens Vendidos',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            if (resumo.topProdutos.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Sem vendas registradas neste dia.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              )
            else
              for (int i = 0; i < resumo.topProdutos.length; i++) ...[
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == 0
                            ? AppColors.primary
                            : AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: i == 0
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            resumo.topProdutos[i].nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${resumo.topProdutos[i].quantidade} un.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatBrl(resumo.topProdutos[i].receita),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                if (i < resumo.topProdutos.length - 1)
                  const Divider(height: 18, color: AppColors.border),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildListaPedidosCard(FechamentoResumo resumo) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pedidos do Dia (${resumo.pedidos.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            if (resumo.pedidos.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Nenhum pedido encontrado para esta data.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              )
            else
              for (int i = 0; i < resumo.pedidos.length; i++) ...[
                _buildPedidoRow(resumo.pedidos[i]),
                if (i < resumo.pedidos.length - 1)
                  const Divider(height: 16, color: AppColors.border),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildPedidoRow(Pedido pedido) {
    final (Color bg, Color fg) = switch (pedido.status) {
      StatusPedido.fila => (AppColors.warningSoft, AppColors.warning),
      StatusPedido.pronto => (AppColors.infoSoft, AppColors.info),
      StatusPedido.finalizado => (AppColors.successSoft, AppColors.success),
      StatusPedido.cancelado => (AppColors.dangerSoft, AppColors.danger),
    };

    return Row(
      children: [
        Text(
          formatNumeroPedido(pedido.numeroDiario),
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 14,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            pedido.status.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${formatTimeBr(pedido.criadoEm)} • ${pedido.formaPagamento.label}'
            '${pedido.identificacao != null && pedido.identificacao!.isNotEmpty ? ' • ${pedido.identificacao}' : ''}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          formatBrl(pedido.total),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: pedido.status == StatusPedido.cancelado
                ? AppColors.textMuted
                : AppColors.textPrimary,
            decoration: pedido.status == StatusPedido.cancelado
                ? TextDecoration.lineThrough
                : null,
          ),
        ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

