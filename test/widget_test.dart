import 'package:delivery_mvp/models/models.dart';
import 'package:delivery_mvp/state/cart_controller.dart';
import 'package:delivery_mvp/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
  });

  group('CartController', () {
    const burger = Produto(
      id: 'p1',
      estabelecimentoId: 'e1',
      nome: 'X-Burguer',
      categoria: 'Lanches',
      preco: 22.0,
      ativo: true,
      ordem: 1,
    );
    const refri = Produto(
      id: 'p2',
      estabelecimentoId: 'e1',
      nome: 'Coca-Cola',
      categoria: 'Bebidas',
      preco: 7.0,
      ativo: true,
      ordem: 1,
    );

    test('soma quantidades e valores corretamente e limpa carrinho', () {
      final cart = CartController();
      expect(cart.isEmpty, isTrue);

      cart.add(burger);
      cart.add(burger);
      cart.add(refri);
      expect(cart.totalQuantidade, 3);
      expect(cart.totalValor, 51.0);
      expect(cart.quantidadeDe('p1'), 2);

      cart.decrement('p1');
      expect(cart.totalQuantidade, 2);
      expect(cart.totalValor, 29.0);

      cart.setFormaPagamento(FormaPagamento.credito);
      expect(cart.formaPagamento, FormaPagamento.credito);

      cart.clear();
      expect(cart.isEmpty, isTrue);
      expect(cart.formaPagamento, FormaPagamento.pix);
    });
  });

  group('FechamentoResumo', () {
    test('calcula faturamento, ticket medio, pagamentos e top 5 ignorando cancelados', () {
      final base = DateTime.utc(2026, 12, 22, 15, 0);
      final pedidos = [
        Pedido(
          id: '1',
          estabelecimentoId: 'e1',
          numeroDiario: 1,
          dataReferencia: '2026-12-22',
          status: StatusPedido.finalizado,
          formaPagamento: FormaPagamento.pix,
          total: 51.0,
          criadoEm: base,
          itens: const [
            PedidoItem(
              nomeProduto: 'X-Burguer',
              precoUnitario: 22.0,
              quantidade: 2,
              subtotal: 44.0,
            ),
            PedidoItem(
              nomeProduto: 'Coca-Cola',
              precoUnitario: 7.0,
              quantidade: 1,
              subtotal: 7.0,
            ),
          ],
        ),
        Pedido(
          id: '2',
          estabelecimentoId: 'e1',
          numeroDiario: 2,
          dataReferencia: '2026-12-22',
          status: StatusPedido.fila,
          formaPagamento: FormaPagamento.credito,
          total: 29.0,
          criadoEm: base,
          itens: const [
            PedidoItem(
              nomeProduto: 'X-Burguer',
              precoUnitario: 22.0,
              quantidade: 1,
              subtotal: 22.0,
            ),
            PedidoItem(
              nomeProduto: 'Coca-Cola',
              precoUnitario: 7.0,
              quantidade: 1,
              subtotal: 7.0,
            ),
          ],
        ),
        Pedido(
          id: '3',
          estabelecimentoId: 'e1',
          numeroDiario: 3,
          dataReferencia: '2026-12-22',
          status: StatusPedido.cancelado,
          formaPagamento: FormaPagamento.dinheiro,
          total: 99.0,
          criadoEm: base,
          itens: const [
            PedidoItem(
              nomeProduto: 'Cancelado',
              precoUnitario: 99.0,
              quantidade: 1,
              subtotal: 99.0,
            ),
          ],
        ),
      ];

      final resumo = FechamentoResumo.fromPedidos(pedidos);
      expect(resumo.faturamentoTotal, 80.0);
      expect(resumo.quantidadePedidos, 2);
      expect(resumo.quantidadeCancelados, 1);
      expect(resumo.ticketMedio, 40.0);

      final pix = resumo.porPagamento.firstWhere((p) => p.forma == FormaPagamento.pix);
      final cred = resumo.porPagamento.firstWhere((p) => p.forma == FormaPagamento.credito);
      expect(pix.total, 51.0);
      expect(pix.quantidadePedidos, 1);
      expect(cred.total, 29.0);

      expect(resumo.topProdutos.first.nome, 'X-Burguer');
      expect(resumo.topProdutos.first.quantidade, 3);
      expect(resumo.topProdutos.any((p) => p.nome == 'Cancelado'), isFalse);
    });
  });

  group('formatters', () {
    test('formata numero do pedido e moeda', () {
      expect(formatNumeroPedido(4), '#004');
      expect(formatNumeroPedido(128), '#128');
      expect(formatBrl(25.5), contains('25,50'));
    });
  });
}
