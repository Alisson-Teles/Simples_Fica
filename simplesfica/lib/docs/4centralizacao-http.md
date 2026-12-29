# F4 — Centralização HTTP

## 1. Objetivo

Centralizar a comunicação HTTP entre o Flutter e a API do Simples Fica, reduzindo duplicações, padronizando requisições e preparando a infraestrutura para a integração da autenticação e do gerenciamento de sessão.

## 2. Arquivos envolvidos

| Arquivo                                 | Alteração                              |
| --------------------------------------- | -------------------------------------- |
| `lib/data/api_client.dart`              | Criação do cliente HTTP centralizado.  |
| `lib/data/categorias_api.dart`          | Integração com o ApiClient.            |
| `test/api_client_test.dart`             | Criação dos testes automatizados HTTP. |
| `test/admin_business_metrics_test.dart` | Correção dos testes administrativos.   |
| `test/admin_demo_state_test.dart`       | Exclusão do arquivo de testes vazio.   |
| `lib/docs/3centralizacao-http.md`       | Documentação técnica da F4.            |

## 3. Centralização HTTP

A classe ApiClient concentra as responsabilidades comuns relacionadas à comunicação com a API:

- Construção e validação das URLs.
- Configuração dos cabeçalhos HTTP.
- Disponibilização dos métodos GET, POST, PUT e DELETE.
- Serialização de objetos em JSON.
- Configuração de timeout.
- Propagação de falhas de comunicação.
- Liberação dos recursos do cliente HTTP.

Os serviços específicos continuam responsáveis pela interpretação das respostas e pela conversão dos dados em seus respectivos modelos.

## 4. Injeção de dependências

O ApiClient permite receber três configurações opcionais:

- Cliente HTTP.
- Endereço base da API.
- Tempo limite das requisições.

Quando essas configurações não são fornecidas, são utilizados os valores padrões da aplicação.

Essa estrutura permite executar testes automatizados utilizando MockClient, sem depender da disponibilidade da API ou do banco de dados.

A injeção de dependências deverá ser preservada durante a integração da autenticação.

## 5. Timeout e falhas de comunicação

O tempo limite padrão das requisições foi definido em 10 segundos.

Foram implementados testes para validar:

- Excesso do tempo limite.
- Falhas de conexão.
- Respostas HTTP de erro.
- Ausência de configuração do endereço da API.

O timeout limita o tempo de espera da aplicação, mas não garante o cancelamento da requisição original.

O ApiClient preserva os códigos HTTP retornados pela API, permitindo que os serviços consumidores realizem os tratamentos específicos.

## 6. Segurança

### 6.1. Validação das URLs

Foi identificado que a utilização de endpoints absolutos poderia direcionar requisições para servidores externos.

Esse comportamento representaria um risco de exposição de informações sensíveis, especialmente após a implementação do Bearer Token.

Foram implementadas as seguintes validações:

- Verificação do endereço base.
- Validação dos protocolos HTTP e HTTPS.
- Verificação da existência do host.
- Rejeição de credenciais embutidas no endereço base.
- Bloqueio de endpoints absolutos.
- Bloqueio de endpoints com autoridade externa.
- Validação do protocolo, host e porta do destino final.
- Preservação dos parâmetros de consulta válidos.

### 6.2. Pontos de atenção para a autenticação

A validação da URL inicial não garante proteção contra redirecionamentos HTTP.

Durante a integração da autenticação, deverão ser revisados:

- Controle de redirecionamentos.
- Envio centralizado do Bearer Token.
- Armazenamento seguro dos tokens.
- Utilização obrigatória de HTTPS em produção.
- Validação da expiração da sessão.
- Tratamento dos códigos HTTP 401 e 403.
- Remoção dos tokens durante o logout.
- Validação das permissões no backend.
- Prevenção da exposição de credenciais em logs.

A segurança das permissões não deverá depender exclusivamente das validações realizadas no Flutter.

As diferenças entre armazenamento e comunicação no Flutter Web, Android e iOS também deverão ser consideradas.

## 7. Testes automatizados do ApiClient

| Nº | Cenário                                | Resultado |
| -- | -------------------------------------- | --------- |
| 01 | Método GET                             | Aprovado  |
| 02 | Construção da URL                      | Aprovado  |
| 03 | Cabeçalhos HTTP                        | Aprovado  |
| 04 | Método POST                            | Aprovado  |
| 05 | Método PUT                             | Aprovado  |
| 06 | Método DELETE                          | Aprovado  |
| 07 | Preservação de erros HTTP              | Aprovado  |
| 08 | Ausência de endereço base              | Aprovado  |
| 09 | Timeout                                | Aprovado  |
| 10 | Falhas de conexão                      | Aprovado  |
| 11 | Bloqueio de endpoints absolutos        | Aprovado  |
| 12 | Bloqueio de autoridades externas       | Aprovado  |
| 13 | Bloqueio de protocolos inválidos       | Aprovado  |
| 14 | Preservação dos parâmetros de consulta | Aprovado  |

Resultado confirmado: 14 de 14 testes aprovados.

## 8. Correções dos testes administrativos

Durante a validação geral do projeto, foram identificadas falhas nos testes administrativos.

### 8.1. Arquivo de testes vazio

O arquivo admin_demo_state_test.dart estava vazio e provocava uma falha durante o carregamento dos testes.

Foi confirmado que o arquivo já estava vazio no commit ad24331, anterior à F4.

O arquivo foi removido sem comprometer a cobertura existente.

### 8.2. Testes de navegação

Os testes administrativos apresentavam dificuldades para localizar componentes que ainda não haviam sido construídos pelas listas roláveis.

Foram realizadas as seguintes correções:

- Substituição de ensureVisible por scrollUntilVisible.
- Validação da tela de destino.
- Validação dos filtros iniciais.
- Verificação da quantidade de estabelecimentos encontrados.
- Rolagem até os estabelecimentos esperados.
- Seleção específica da área de rolagem vertical.

Nenhuma regra de negócio administrativa foi modificada para permitir a aprovação dos testes.

Resultado confirmado: 7 de 7 testes administrativos aprovados.

## 9. Dívidas técnicas

Foram identificadas as seguintes pendências:

- Importações relativas nos testes antigos.
- Método \_limparFiltros não utilizado na ExploreView.
- Revisão da política de redirecionamentos antes do envio de tokens.

As duas primeiras pendências poderão ser tratadas posteriormente, desde que não comprometam o funcionamento do aplicativo.

A revisão dos redirecionamentos deverá ocorrer durante a integração da autenticação.

## 10. Integração com a autenticação

A implementação da autenticação desenvolvida pelo Mateus deverá ser analisada antes da integração definitiva.

Deverão ser preservadas as funcionalidades de ambos os desenvolvimentos, evitando duplicações na comunicação HTTP e no gerenciamento de sessão.

Será necessário verificar:

- Estrutura do cliente HTTP utilizado na autenticação.
- Contrato dos endpoints de autenticação.
- Modelos de requisição e resposta.
- Armazenamento e recuperação dos tokens.
- Expiração da sessão.
- Envio do Bearer Token.
- Permissões de acesso.
- Tratamento de erros.
- Dependências adicionadas ao Flutter.

Após a integração, deverão ser realizados novos testes automatizados e funcionais.

## 11. Checklist de encerramento

- [x] Centralização HTTP.
- [x] Integração das categorias.
- [x] Injeção de dependências.
- [x] Timeout configurável.
- [x] Validação das URLs.
- [x] Testes automatizados do ApiClient.
- [x] Correção dos testes administrativos.
- [x] Documentação técnica.
- [x] Execução geral dos testes.
- [x] Análise estática final.
- [x] Revalidação funcional com a API.
- [x] Commit e push.
- [ ] Integração com as alterações de autenticação.
- [ ] Validação pós-merge.

## 12. Considerações finais

A F4 estabelece uma infraestrutura centralizada de comunicação HTTP para o Simples Fica.

Sua implementação prepara o aplicativo para a integração de serviços autenticados, mas não representa, isoladamente, a conclusão da segurança ou da autenticação do sistema.

A conclusão definitiva dependerá da integração das alterações dos desenvolvedores e da validação conjunta das funcionalidades.
