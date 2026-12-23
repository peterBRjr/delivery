import 'package:flutter/material.dart';

enum FormaPagamento {
  pix('pix', 'Pix', Icons.pix_rounded),
  credito('credito', 'Crédito', Icons.credit_card_rounded),
  debito('debito', 'Débito', Icons.payments_outlined),
  dinheiro('dinheiro', 'Dinheiro', Icons.attach_money_rounded);

  const FormaPagamento(this.dbValue, this.label, this.icon);

  final String dbValue;
  final String label;
  final IconData icon;

  static FormaPagamento fromDb(String? value) {
    return FormaPagamento.values.firstWhere(
      (item) => item.dbValue == value,
      orElse: () => FormaPagamento.pix,
    );
  }
}

enum StatusPedido {
  fila('fila', 'Na Fila'),
  pronto('pronto', 'Pronto'),
  finalizado('finalizado', 'Finalizado'),
  cancelado('cancelado', 'Cancelado');

  const StatusPedido(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static StatusPedido fromDb(String? value) {
    return StatusPedido.values.firstWhere(
      (item) => item.dbValue == value,
      orElse: () => StatusPedido.fila,
    );
  }
}

class Estabelecimento {
  const Estabelecimento({
    required this.id,
    required this.nome,
    required this.slug,
    required this.papel,
  });

  final String id;
  final String nome;
  final String slug;
  final String papel;

  factory Estabelecimento.fromMap(Map<String, dynamic> map, {String? papel}) {
    return Estabelecimento(
      id: map['id'] as String,
      nome: map['nome'] as String,
      slug: map['slug'] as String,
      papel: papel ?? 'operador',
    );
  }
}

class Produto {
  const Produto({
    required this.id,
    required this.estabelecimentoId,
    required this.nome,
    required this.categoria,
    required this.preco,
    required this.ativo,
    required this.ordem,
  });

  final String id;
  final String estabelecimentoId;
  final String nome;
  final String categoria;
  final double preco;
  final bool ativo;
  final int ordem;

  factory Produto.fromMap(Map<String, dynamic> map) {
    return Produto(
      id: map['id'] as String,
      estabelecimentoId: map['estabelecimento_id'] as String,
      nome: map['nome'] as String,
      categoria: (map['categoria'] as String?) ?? 'Geral',
      preco: _toDouble(map['preco']),
      ativo: (map['ativo'] as bool?) ?? true,
      ordem: (map['ordem'] as int?) ?? 0,
    );
  }
}

class PedidoItem {
  const PedidoItem({
    this.id,
    this.pedidoId,
    this.produtoId,
    required this.nomeProduto,
    required this.precoUnitario,
    required this.quantidade,
    required this.subtotal,
  });

  final String? id;
  final String? pedidoId;
  final String? produtoId;
  final String nomeProduto;
  final double precoUnitario;
  final int quantidade;
  final double subtotal;

  factory PedidoItem.fromMap(Map<String, dynamic> map) {
    return PedidoItem(
      id: map['id'] as String?,
      pedidoId: map['pedido_id'] as String?,
      produtoId: map['produto_id'] as String?,
      nomeProduto: (map['nome_produto'] as String?) ?? 'Item',
      precoUnitario: _toDouble(map['preco_unitario']),
      quantidade: (map['quantidade'] as num?)?.toInt() ?? 0,
      subtotal: _toDouble(map['subtotal']),
    );
  }
}

class Pedido {
  const Pedido({
    required this.id,
    required this.estabelecimentoId,
    required this.numeroDiario,
    required this.dataReferencia,
    required this.status,
    required this.formaPagamento,
    this.identificacao,
    this.observacao,
    required this.total,
    required this.criadoEm,
    this.prontoEm,
    this.finalizadoEm,
    this.itens = const [],
  });

  final String id;
  final String estabelecimentoId;
  final int numeroDiario;
  final String dataReferencia;
  final StatusPedido status;
  final FormaPagamento formaPagamento;
  final String? identificacao;
  final String? observacao;
  final double total;
  final DateTime criadoEm;
  final DateTime? prontoEm;
  final DateTime? finalizadoEm;
  final List<PedidoItem> itens;

  Pedido copyWith({List<PedidoItem>? itens, StatusPedido? status}) {
    return Pedido(
      id: id,
      estabelecimentoId: estabelecimentoId,
      numeroDiario: numeroDiario,
      dataReferencia: dataReferencia,
      status: status ?? this.status,
      formaPagamento: formaPagamento,
      identificacao: identificacao,
      observacao: observacao,
      total: total,
      criadoEm: criadoEm,
      prontoEm: prontoEm,
      finalizadoEm: finalizadoEm,
      itens: itens ?? this.itens,
    );
  }

  factory Pedido.fromMap(Map<String, dynamic> map) {
    final rawItens = map['pedido_itens'];
    final itens = rawItens is List
        ? rawItens
              .whereType<Map<String, dynamic>>()
              .map(PedidoItem.fromMap)
              .toList()
        : const <PedidoItem>[];

    return Pedido(
      id: map['id'] as String,
      estabelecimentoId: map['estabelecimento_id'] as String,
      numeroDiario: (map['numero_diario'] as num?)?.toInt() ?? 0,
      dataReferencia: (map['data_referencia'] as String?) ?? '',
      status: StatusPedido.fromDb(map['status'] as String?),
      formaPagamento: FormaPagamento.fromDb(map['forma_pagamento'] as String?),
      identificacao: map['identificacao'] as String?,
      observacao: map['observacao'] as String?,
      total: _toDouble(map['total']),
      criadoEm:
          DateTime.tryParse(map['criado_em'] as String? ?? '') ??
          DateTime.now().toUtc(),
      prontoEm: DateTime.tryParse(map['pronto_em'] as String? ?? ''),
      finalizadoEm: DateTime.tryParse(map['finalizado_em'] as String? ?? ''),
      itens: itens,
    );
  }
}

class CartItem {
  const CartItem({required this.produto, required this.quantidade});

  final Produto produto;
  final int quantidade;

  double get subtotal => produto.preco * quantidade;

  CartItem copyWith({int? quantidade}) {
    return CartItem(produto: produto, quantidade: quantidade ?? this.quantidade);
  }
}

class PagamentoResumo {
  const PagamentoResumo({
    required this.forma,
    required this.quantidadePedidos,
    required this.total,
  });

  final FormaPagamento forma;
  final int quantidadePedidos;
  final double total;
}

class TopProdutoResumo {
  const TopProdutoResumo({
    required this.nome,
    required this.quantidade,
    required this.receita,
  });

  final String nome;
  final int quantidade;
  final double receita;
}

class FechamentoResumo {
  const FechamentoResumo({
    required this.faturamentoTotal,
    required this.quantidadePedidos,
    required this.quantidadeCancelados,
    required this.ticketMedio,
    required this.porPagamento,
    required this.topProdutos,
    required this.pedidos,
  });

  final double faturamentoTotal;
  final int quantidadePedidos;
  final int quantidadeCancelados;
  final double ticketMedio;
  final List<PagamentoResumo> porPagamento;
  final List<TopProdutoResumo> topProdutos;
  final List<Pedido> pedidos;

  factory FechamentoResumo.fromPedidos(List<Pedido> todosPedidos) {
    final validos = todosPedidos
        .where((p) => p.status != StatusPedido.cancelado)
        .toList();
    final cancelados = todosPedidos.length - validos.length;

    double total = 0;
    final pagQtd = <FormaPagamento, int>{
      for (final f in FormaPagamento.values) f: 0,
    };
    final pagTotal = <FormaPagamento, double>{
      for (final f in FormaPagamento.values) f: 0.0,
    };
    final prodQtd = <String, int>{};
    final prodReceita = <String, double>{};

    for (final pedido in validos) {
      total += pedido.total;
      pagQtd[pedido.formaPagamento] = (pagQtd[pedido.formaPagamento] ?? 0) + 1;
      pagTotal[pedido.formaPagamento] =
          (pagTotal[pedido.formaPagamento] ?? 0) + pedido.total;

      for (final item in pedido.itens) {
        prodQtd[item.nomeProduto] =
            (prodQtd[item.nomeProduto] ?? 0) + item.quantidade;
        prodReceita[item.nomeProduto] =
            (prodReceita[item.nomeProduto] ?? 0) + item.subtotal;
      }
    }

    final porPagamento = FormaPagamento.values
        .map(
          (f) => PagamentoResumo(
            forma: f,
            quantidadePedidos: pagQtd[f] ?? 0,
            total: pagTotal[f] ?? 0,
          ),
        )
        .toList();

    final topProdutos =
        prodQtd.entries
            .map(
              (entry) => TopProdutoResumo(
                nome: entry.key,
                quantidade: entry.value,
                receita: prodReceita[entry.key] ?? 0,
              ),
            )
            .toList()
          ..sort((a, b) {
            final byQty = b.quantidade.compareTo(a.quantidade);
            if (byQty != 0) return byQty;
            return b.receita.compareTo(a.receita);
          });

    final ticket = validos.isEmpty ? 0.0 : total / validos.length;

    return FechamentoResumo(
      faturamentoTotal: total,
      quantidadePedidos: validos.length,
      quantidadeCancelados: cancelados,
      ticketMedio: ticket,
      porPagamento: porPagamento,
      topProdutos: topProdutos.take(5).toList(),
      pedidos: todosPedidos,
    );
  }
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  return 0.0;
}

