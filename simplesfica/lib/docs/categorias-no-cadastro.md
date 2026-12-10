# Sprint 1 — Categorias da API no cadastro de negócio

Ao abrir **Cadastrar negócio** no perfil de comerciante, o Flutter consulta as categorias ativas do Simples Fica. Uma categoria cadastrada no SQL Server passa a aparecer no seletor ao reabrir o formulário, sem editar a lista no código Dart. Nesta etapa, o formulário ainda salva os dados do negócio na sessão de demonstração.

## Arquivos da integração

Caminhos relativos à pasta do Flutter que contém o `pubspec.yaml`.

| Arquivo | Alteração | Responsabilidade |
|---|---|---|
| `lib/data/categorias_api.dart` | Adicionado | Define `CategoriaApi` e `buscarCategorias()`. Lê `API_BASE_URL`, chama a rota e converte o JSON em uma lista com os identificadores e os nomes das categorias. |
| `lib/views/merchant/business_registration_view.dart` | Modificado | Substitui a lista fixa pela consulta na abertura do formulário. Exibe o nome, controla a seleção e permite repetir a consulta em caso de falha. |
| `pubspec.yaml` | Dependência da feature | Declara o pacote `http`, usado na requisição. |
| `pubspec.lock` | Resolução de dependências | Registra as versões resolvidas pelo gerenciador de pacotes do Flutter. |

## Contrato e comportamento da tela

A rota pública `GET /api/categorias` devolve um array JSON com os campos `id`, `nome` e `ativa`. A API filtra as categorias ativas e ordena pelo nome. O Flutter usa a URL da API e a conexão com o SQL Server fica no backend.

| Situação | Resultado esperado |
|---|---|
| Formulário aberto | A consulta inicia em `initState()` e o campo mostra um indicador de carregamento. |
| Resposta com categorias | O seletor mostra os nomes retornados. Na edição, recupera a categoria anterior se ela continuar disponível. |
| Resposta vazia (`[]`) | A tela mostra “Nenhuma categoria disponível” e permite atualizar a lista. |
| Falha de conexão | A tela informa a falha e oferece “Tentar novamente”. Após a recuperação da API, a lista pode ser carregada com o formulário aberto. |

## Como reproduzir no Chrome

1. Com a VPN conectada e a API local em execução, abra `https://localhost:63507/api/categorias` e confira a resposta.
2. Em outro terminal, na pasta do Flutter, execute:

   ```powershell
   flutter pub get
   flutter run -d chrome --web-hostname localhost --web-port 5173 --dart-define=API_BASE_URL=https://localhost:63507/
   ```

3. Entre pelo acesso de demonstração **Comerciante**, abra **Cadastrar negócio** e compare o seletor **Categoria** com o JSON.

## Evidências da validação manual

- **Consulta de ponta a ponta:** Alisson cadastrou uma categoria de teste no banco compartilhado e confirmou sua presença tanto no JSON da API quanto no seletor do Flutter.
- **Recuperação da conexão:** com a API interrompida, a nova consulta exibiu a falha. Após religar a API, a ação **Tentar novamente** recuperou a lista.
