import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/sound_service.dart';
import '../services/supabase_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class CozinhaScreen extends StatefulWidget {
  const CozinhaScreen({
    super.key,
    required this.estabelecimento,
    required this.service,
    required this.sound,
  });

  final Estabelecimento estabelecimento;
  final SupabaseService service;
  final SoundService sound;

  @override
  State<CozinhaScreen> createState() => _CozinhaScreenState();
}

class _CozinhaScreenState extends State<CozinhaScreen> {
  StreamSubscription<List<Pedido>>? _subscription;
  Timer? _clockTimer;
  final ValueNotifier<DateTime> _now = ValueNotifier<DateTime>(DateTime.now());

  List<Pedido> _pedidosHoje = const [];
  final Map<String, List<PedidoItem>> _itensCache = {};
  final Set<String> _fetchingItens = {};
  final Set<String> _updatingIds = {};
  final Set<String> _seenFilaIds = {};

  bool _initialLoaded = false;
  bool _streamError = false;
  String? _errorText;
  int _mobileColumnIndex = 0; // 0 = Na Fila, 1 = Pronto

  @override
  void initState() {
    super.initState();
    _iniciarStream();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _now.value = DateTime.now();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _clockTimer?.cancel();
    _now.dispose();
    super.dispose();
  }

  void _iniciarStream() {
    _subscription?.cancel();
    setState(() {
      _streamError = false;
      _errorText = null;
    });

    _subscription = widget.service
        .streamPedidosEstabelecimento(widget.estabelecimento.id)
        .listen(
          _onPedidosUpdate,
          onError: (Object error) {
            if (!mounted) return;
            setState(() {
              _streamError = true;
              _errorText = 'Conexão em tempo real instável: $error';
            });
          },
        );
  }

  void _onPedidosUpdate(List<Pedido> allRows) {
    final hojeIso = formatIsoDate(hojeBrasil());
    final ativos = allRows
        .where(
          (p) =>
              p.dataReferencia == hojeIso &&
              (p.status == StatusPedido.fila ||
                  p.status == StatusPedido.pronto),
        )
        .toList();

    final currentFilaIds = ativos
        .where((p) => p.status == StatusPedido.fila)
        .map((p) => p.id)
        .toSet();

    bool chegouNovoNaFila = false;
    if (_initialLoaded) {
      for (final id in currentFilaIds) {
        if (!_seenFilaIds.contains(id)) {
          chegouNovoNaFila = true;
          break;
        }
      }
    }
    _seenFilaIds.addAll(currentFilaIds);

    final enriched = ativos
        .map((p) => p.copyWith(itens: _itensCache[p.id] ?? const []))
        .toList();

    if (!mounted) return;
    setState(() {
      _pedidosHoje = enriched;
      _initialLoaded = true;
      _streamError = false;
      _errorText = null;
    });

    if (chegouNovoNaFila) {
      unawaited(widget.sound.playNewOrderAlert());
    }

    final missingIds = ativos
        .map((p) => p.id)
        .where((id) => !_itensCache.containsKey(id) && !_fetchingItens.contains(id))
        .toList();

    if (missingIds.isNotEmpty) {
      unawaited(_buscarItensFaltantes(missingIds));
    }
  }

  Future<void> _buscarItensFaltantes(List<String> ids) async {
    _fetchingItens.addAll(ids);
    try {
      final map = await widget.service.buscarItensPorPedidos(ids);
      if (!mounted) return;
      for (final id in ids) {
        _itensCache[id] = map[id] ?? const [];
      }
      setState(() {
        _pedidosHoje = _pedidosHoje
            .map((p) => p.copyWith(itens: _itensCache[p.id] ?? const []))
            .toList();
      });
    } catch (e) {
      debugPrint('Erro ao carregar itens da cozinha: $e');
    } finally {
      _fetchingItens.removeAll(ids);
    }
  }

  Future<void> _mudarStatus(Pedido pedido, StatusPedido novoStatus) async {
    if (_updatingIds.contains(pedido.id)) return;
    setState(() => _updatingIds.add(pedido.id));
    try {
      await widget.service.atualizarStatusPedido(
        pedidoId: pedido.id,
        novoStatus: novoStatus,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.danger,
          content: Text('Erro ao atualizar pedido: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _updatingIds.remove(pedido.id));
      }
    }
  }

  Future<void> _ativarSom() async {
    final ok = await widget.sound.enableAndTest();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ok ? AppColors.success : AppColors.danger,
        content: Text(
          ok
              ? 'Alerta sonoro ativado para este turno!'
              : 'Não foi possível reproduzir o áudio neste navegador.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final naFila = _pedidosHoje
        .where((p) => p.status == StatusPedido.fila)
        .toList();
    final prontos = _pedidosHoje
        .where((p) => p.status == StatusPedido.pronto)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTopBar(),
        const Divider(height: 1, color: AppColors.border),
        if (_streamError && _errorText != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppColors.dangerSoft,
            child: Row(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  color: AppColors.danger,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _iniciarStream,
                  child: const Text('Reconectar'),
                ),
              ],
            ),
          ),
        Expanded(
          child: !_initialLoaded
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 720;
                    if (isWide) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _buildColumn(
                                title: 'Na Fila',
                                count: naFila.length,
                                accent: AppColors.warning,
                                orders: naFila,
                                isFila: true,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildColumn(
                                title: 'Pronto para Entrega',
                                count: prontos.length,
                                accent: AppColors.success,
                                orders: prontos,
                                isFila: false,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: SegmentedButton<int>(
                            segments: [
                              ButtonSegment<int>(
                                value: 0,
                                label: Text('Na Fila (${naFila.length})'),
                                icon: const Icon(Icons.local_fire_department_rounded),
                              ),
                              ButtonSegment<int>(
                                value: 1,
                                label: Text('Prontos (${prontos.length})'),
                                icon: const Icon(Icons.check_circle_outline_rounded),
                              ),
                            ],
                            selected: {_mobileColumnIndex},
                            onSelectionChanged: (values) {
                              setState(() => _mobileColumnIndex = values.first);
                            },
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            child: _mobileColumnIndex == 0
                                ? _buildColumn(
                                    title: 'Na Fila',
                                    count: naFila.length,
                                    accent: AppColors.warning,
                                    orders: naFila,
                                    isFila: true,
                                  )
                                : _buildColumn(
                                    title: 'Pronto para Entrega',
                                    count: prontos.length,
                                    accent: AppColors.success,
                                    orders: prontos,
                                    isFila: false,
                                  ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTopBar() {
    return ValueListenableBuilder<bool>(
      valueListenable: widget.sound.enabled,
      builder: (context, soundOn, _) {
        return Container(
          color: soundOn ? AppColors.surface : AppColors.warningSoft,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _streamError
                          ? AppColors.danger
                          : AppColors.success,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _streamError ? 'Offline' : 'Tempo real ativo',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '• Hoje (${formatDateBr(hojeBrasil())})',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!soundOn)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: _ativarSom,
                      icon: const Icon(Icons.volume_up_rounded),
                      label: const Text('Ativar Alerta Sonoro'),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.successSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_active_rounded,
                            size: 16,
                            color: AppColors.success,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Som ativo',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    TextButton.icon(
                      onPressed: () => widget.sound.playNewOrderAlert(),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Testar'),
                    ),
                  ],
                  IconButton(
                    tooltip: 'Reconectar fila',
                    onPressed: _iniciarStream,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildColumn({
    required String title,
    required int count,
    required Color accent,
    required List<Pedido> orders,
    required bool isFila,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(15),
              ),
              border: Border(
                bottom: BorderSide(color: accent.withValues(alpha: 0.25)),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isFila
                      ? Icons.local_fire_department_rounded
                      : Icons.check_circle_rounded,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: orders.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        isFila
                            ? 'Nenhum pedido na fila agora'
                            : 'Nenhum pedido pronto aguardando retirada',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      return _buildOrderCard(orders[index], isFila: isFila);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(Pedido pedido, {required bool isFila}) {
    final busy = _updatingIds.contains(pedido.id);

    return ValueListenableBuilder<DateTime>(
      valueListenable: _now,
      builder: (context, now, _) {
        final mins = elapsedMinutes(pedido.criadoEm, now);
        final timeColor = !isFila
            ? AppColors.success
            : mins >= 20
            ? AppColors.danger
            : mins >= 10
            ? AppColors.warning
            : AppColors.textSecondary;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isFila && mins >= 20
                  ? AppColors.danger
                  : AppColors.border,
              width: isFila && mins >= 20 ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    formatNumeroPedido(pedido.numeroDiario),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (pedido.identificacao != null &&
                      pedido.identificacao!.isNotEmpty)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.infoSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          pedido.identificacao!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.info,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatElapsed(pedido.criadoEm, now),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: timeColor,
                        ),
                      ),
                      Text(
                        formatTimeBr(pedido.criadoEm),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  PopupMenuButton<StatusPedido>(
                    enabled: !busy,
                    tooltip: 'Mais ações',
                    onSelected: (status) => _mudarStatus(pedido, status),
                    itemBuilder: (_) => [
                      if (!isFila)
                        const PopupMenuItem(
                          value: StatusPedido.fila,
                          child: Text('Voltar para fila'),
                        ),
                      const PopupMenuItem(
                        value: StatusPedido.cancelado,
                        child: Text(
                          'Cancelar pedido',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (pedido.itens.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    'Carregando itens...',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                )
              else
                for (final item in pedido.itens)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          constraints: const BoxConstraints(minWidth: 28),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${item.quantidade}x',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.nomeProduto,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              if (pedido.observacao != null &&
                  pedido.observacao!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.sticky_note_2_outlined,
                        size: 16,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          pedido.observacao!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor:
                      isFila ? AppColors.warning : AppColors.success,
                ),
                onPressed: busy
                    ? null
                    : () => _mudarStatus(
                        pedido,
                        isFila ? StatusPedido.pronto : StatusPedido.finalizado,
                      ),
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        isFila
                            ? Icons.check_rounded
                            : Icons.done_all_rounded,
                      ),
                label: Text(isFila ? 'Marcar Pronto' : 'Finalizar'),
              ),
            ],
          ),
        );
      },
    );
  }
}
