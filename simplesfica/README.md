# Simples Fica • Flutter

**O que fica perto, fica fácil.**

A autenticação e as categorias usam a API configurada. Negócios, favoritos, gestão administrativa, edição de perfil e vendas continuam locais. O login de demonstração só aparece em debug e pode ser desligado.

Consulte [a revisão F4 e F5](docs/F4_F5.md) para permissões, segurança, resultados, contrato da API e homologação. O [inventário de alterações](docs/ARQUIVOS.md) identifica os arquivos a comparar ao atualizar um checkout existente.

## Execução

Use Flutter 3.47.9 com Dart 3.13.7 na pasta que contém pubspec.yaml. O endereço abaixo é um exemplo. Substitua pela origem do ambiente.

```powershell
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter run -d chrome --web-port 5173 --dart-define=API_BASE_URL=https://api.example.test
```

Para rodar sem demonstração, acrescente `--dart-define=ENABLE_DEMO=false`. O catálogo demonstrativo é compartilhado pelas contas locais. Os favoritos ficam separados por conta até o processo terminar. A sessão real é restaurada com credenciais do armazenamento seguro e consulta ao servidor.

## Visibilidade do catálogo

```dart
bool get visivelPublicamente =>
    publicado && status == StatusNegocioAdmin.ativo;
```

Somente negócios **ativos E publicados** aparecem na Home/Explorar. Os suspensos/inativos continuam visíveis ao Administrador. O estado `aberto` de um estabelecimento mock se refere ao funcionamento demonstrativo do local, não à aprovação administrativa.

As campanhas só aparecem ao público se o anúncio estiver ativo e seu negócio estiver visível; a Home lista patrocinados separadamente da seção orgânica, e a Explorar continua com busca e ordenação independentes de publicidade. A prévia do anúncio criada pelo Comerciante **não publica a campanha automaticamente**.

## Cadastro e publicação entre perfis demo

1. Entre como Comerciante. A **Tech Cell — Demonstração** é criada como negócio local de teste, com ofertas e uma venda fictícia.
2. Entre como Administrador; o negócio local deve constar na listagem administrativa como **não publicado**.
3. Publique o negócio. A publicação somente é aceita se estiver **ativo e tiver oferta ativa**.
4. Troque para Cliente. O negócio aparece na Explorar, com detalhes e ofertas da sessão.
5. Volte ao Administrador e suspenda esse negócio. Ele some da Home/Explorar; se estiver favoritado no mesmo perfil/sessão, é tratado como indisponível no cartão de favoritos.
6. Editar catálogo do Comerciante não deve reativar ou republicar automaticamente negócio suspenso.

## Gestão local

O administrador acompanha indicadores de usuários e estabelecimentos, anúncios, denúncias, financeiro e auditoria. As telas usam o estado da sessão atual. Mudanças no painel são simulações e não revogam logins no servidor.

A classificação usa ofertas ativas. Produtos indicam comércio, serviços indicam prestação e a presença de ambos conta uma única vez. A suspensão altera a visibilidade e preserva a classificação.
