import 'package:flutter/foundation.dart';

import '../models/models.dart';

class CartController extends ChangeNotifier {
  final Map<String, CartItem> _items = {};
  FormaPagamento _formaPagamento = FormaPagamento.pix;
  String _identificacao = '';
  String _observacao = '';

  List<CartItem> get items => _items.values.toList(growable: false);
  bool get isEmpty => _items.isEmpty;
  FormaPagamento get formaPagamento => _formaPagamento;
  String get identificacao => _identificacao;
  String get observacao => _observacao;

  int get totalQuantidade =>
      _items.values.fold<int>(0, (sum, item) => sum + item.quantidade);

  double get totalValor =>
      _items.values.fold<double>(0, (sum, item) => sum + item.subtotal);

  int quantidadeDe(String produtoId) => _items[produtoId]?.quantidade ?? 0;

  void add(Produto produto) {
    final existing = _items[produto.id];
    if (existing == null) {
      _items[produto.id] = CartItem(produto: produto, quantidade: 1);
    } else {
      _items[produto.id] = existing.copyWith(
        quantidade: existing.quantidade + 1,
      );
    }
    notifyListeners();
  }

  void decrement(String produtoId) {
    final existing = _items[produtoId];
    if (existing == null) return;
    if (existing.quantidade <= 1) {
      _items.remove(produtoId);
    } else {
      _items[produtoId] = existing.copyWith(
        quantidade: existing.quantidade - 1,
      );
    }
    notifyListeners();
  }

  void remove(String produtoId) {
    if (_items.remove(produtoId) != null) {
      notifyListeners();
    }
  }

  void setFormaPagamento(FormaPagamento forma) {
    if (_formaPagamento == forma) return;
    _formaPagamento = forma;
    notifyListeners();
  }

  void setIdentificacao(String value) {
    _identificacao = value;
  }

  void setObservacao(String value) {
    _observacao = value;
  }

  void clear() {
    _items.clear();
    _identificacao = '';
    _observacao = '';
    _formaPagamento = FormaPagamento.pix;
    notifyListeners();
  }
}

