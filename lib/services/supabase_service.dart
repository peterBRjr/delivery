import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../utils/formatters.dart';

class SupabaseService {
  SupabaseService(this._client);

  final SupabaseClient _client;

  Future<Estabelecimento?> carregarEstabelecimentoAtual() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;

    final vinculo = await _client
        .from('estabelecimento_usuarios')
        .select('estabelecimento_id, papel, estabelecimentos(id, nome, slug)')
        .eq('user_id', user.id)
        .maybeSingle();

    if (vinculo == null) return null;

    final rawEstab = vinculo['estabelecimentos'];
    if (rawEstab is! Map<String, dynamic>) return null;

    return Estabelecimento.fromMap(
      rawEstab,
      papel: vinculo['papel'] as String?,
    );
  }

  Future<List<Produto>> listarProdutos(String estabelecimentoId) async {
    final rows = await _client
        .from('produtos')
        .select()
        .eq('estabelecimento_id', estabelecimentoId)
        .eq('ativo', true)
        .order('categoria', ascending: true)
        .order('ordem', ascending: true)
        .order('nome', ascending: true);

    return (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(Produto.fromMap)
        .toList();
  }

  /// Cria pedido e itens atomicamente via RPC no Supabase,
  /// garantindo numero_diario sequencial e precos validados no servidor.
  Future<Pedido> criarPedido({
    required List<CartItem> itens,
    required FormaPagamento formaPagamento,
    String? identificacao,
    String? observacao,
  }) async {
    final payloadItens = itens
        .map(
          (item) => {
            'produto_id': item.produto.id,
            'quantidade': item.quantidade,
          },
        )
        .toList();

    final response = await _client.rpc(
      'criar_pedido',
      params: {
        'p_forma_pagamento': formaPagamento.dbValue,
        'p_itens': payloadItens,
        'p_identificacao': identificacao,
        'p_observacao': observacao,
      },
    );

    final data = Map<String, dynamic>.from(response as Map);
    return Pedido.fromMap(data);
  }

  /// Stream em tempo real somente da tabela pedidos para o estabelecimento.
  /// Filtro por data e status ('fila' / 'pronto') e feito no cliente
  /// porque o Supabase Realtime aceita apenas 1 filtro simples no stream.
  Stream<List<Pedido>> streamPedidosEstabelecimento(String estabelecimentoId) {
    return _client
        .from('pedidos')
        .stream(primaryKey: ['id'])
        .eq('estabelecimento_id', estabelecimentoId)
        .order('criado_em', ascending: true)
        .map((rows) => rows.map(Pedido.fromMap).toList());
  }

  Future<Map<String, List<PedidoItem>>> buscarItensPorPedidos(
    List<String> pedidoIds,
  ) async {
    if (pedidoIds.isEmpty) return const {};

    final rows = await _client
        .from('pedido_itens')
        .select('id, pedido_id, produto_id, nome_produto, preco_unitario, quantidade, subtotal')
        .inFilter('pedido_id', pedidoIds);

    final map = <String, List<PedidoItem>>{};
    for (final raw in rows as List) {
      if (raw is! Map<String, dynamic>) continue;
      final item = PedidoItem.fromMap(raw);
      final pid = item.pedidoId;
      if (pid == null) continue;
      map.putIfAbsent(pid, () => <PedidoItem>[]).add(item);
    }
    return map;
  }

  Future<void> atualizarStatusPedido({
    required String pedidoId,
    required StatusPedido novoStatus,
  }) async {
    await _client
        .from('pedidos')
        .update({'status': novoStatus.dbValue})
        .eq('id', pedidoId);
  }

  /// Consulta unica do Fechamento do Dia com embed dos itens.
  Future<FechamentoResumo> carregarFechamentoDoDia({
    required String estabelecimentoId,
    required DateTime data,
  }) async {
    final dataIso = formatIsoDate(data);
    final rows = await _client
        .from('pedidos')
        .select(
          'id, estabelecimento_id, numero_diario, data_referencia, status, '
          'forma_pagamento, identificacao, observacao, total, criado_em, '
          'pronto_em, finalizado_em, '
          'pedido_itens(id, pedido_id, produto_id, nome_produto, preco_unitario, quantidade, subtotal)',
        )
        .eq('estabelecimento_id', estabelecimentoId)
        .eq('data_referencia', dataIso)
        .order('criado_em', ascending: false);

    final pedidos = (rows as List)
        .whereType<Map<String, dynamic>>()
        .map(Pedido.fromMap)
        .toList();

    return FechamentoResumo.fromPedidos(pedidos);
  }
}

