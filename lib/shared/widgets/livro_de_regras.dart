import 'package:material_ui/material_ui.dart';

import '../../domain/entities/categoria.dart';
import '../links.dart' show abrirLink;
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'basicos.dart';

/// Livro de regras da temporada: o próprio documento da Organização no
/// Google Docs, em modo de leitura. Toda edição no documento aparece no app na
/// hora, sem publicar o site nem nova versão nas lojas.
const docLivroDeRegrasMaster2027 = '1Oh_7AXFMTNhMYDg1q_4xQ9aHZyg_o9QuEQT9zocV0rE';

String? urlLivroDeRegras(Categoria c) => switch (c) {
  Categoria.master => 'https://docs.google.com/document/d/$docLivroDeRegrasMaster2027/preview',
  _ => null,
};

/// Cartão "Livro de regras 2027" da categoria.
class CartaoLivroDeRegras extends StatelessWidget {
  final Categoria categoria;

  /// Dentro de um bloco que já é cartão (computador), sem cartão próprio.
  final bool emCartao;
  const CartaoLivroDeRegras(this.categoria, {super.key, this.emCartao = true});

  @override
  Widget build(BuildContext context) {
    final url = urlLivroDeRegras(categoria);
    final conteudo = Semantics(
      button: url != null,
      label: url == null
          ? 'Livro de regras do ${categoria.nome} ainda não publicado'
          : 'Abrir o livro de regras 2027 do ${categoria.nome}',
      excludeSemantics: true,
      child: InkWell(
        onTap: url == null ? null : () => abrirLink(url),
        borderRadius: AppRadius.cartao,
        child: Padding(
          padding: EdgeInsets.all(emCartao ? AppSpacing.md : 0),
          child: Row(
            children: [
              const Icon(Icons.menu_book_rounded, color: AppColors.verde, size: 28),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Livro de regras 2027', style: AppTextStyles.nome.copyWith(fontSize: 15)),
                    Text(
                      url == null
                          ? 'O regulamento do ${categoria.nome} ainda não foi publicado.'
                          : 'Regulamento do ${categoria.nome} · sempre a versão mais recente',
                      style: AppTextStyles.pequeno,
                    ),
                  ],
                ),
              ),
              if (url != null) const Icon(Icons.open_in_new_rounded, color: AppColors.dica, size: 20),
            ],
          ),
        ),
      ),
    );
    if (!emCartao) return conteudo;
    return Cartao(padding: EdgeInsets.zero, child: conteudo);
  }
}
