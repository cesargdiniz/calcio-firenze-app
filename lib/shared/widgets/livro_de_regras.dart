import 'package:material_ui/material_ui.dart';

import '../../domain/entities/categoria.dart';
import '../links.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'basicos.dart';

/// Livro de regras da temporada (PDF no site; o app abre no navegador ou no
/// leitor de PDF do aparelho). Para trocar o arquivo basta publicar o site:
/// as versões das lojas abrem sempre o endereço.
String? urlLivroDeRegras(Categoria c) => switch (c) {
  Categoria.master => '$siteCalcio/regulamento/master-2027.pdf',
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
                          : 'Regulamento do ${categoria.nome} · PDF',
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
