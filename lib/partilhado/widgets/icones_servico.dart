import 'package:flutter/material.dart';

import 'package:project_x/funcionalidades/inicio/dominio/servico.dart';

extension IconeServico on Servico {
  IconData get icone => switch (this) {
    Servico.taxi => Icons.local_taxi_rounded,
    Servico.comida => Icons.restaurant_rounded,
    Servico.farmacias => Icons.local_pharmacy_rounded,
    Servico.profissionais => Icons.handyman_rounded,
    Servico.riquezaNossaTerra => Icons.shopping_basket_rounded,
    Servico.eventos => Icons.celebration_rounded,
    Servico.xitique => Icons.savings_rounded,
  };
}
