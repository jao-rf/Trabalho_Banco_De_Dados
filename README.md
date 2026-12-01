# Controle de Almoxarifado e Empréstimos do PET

Trabalho final da disciplina de Banco de Dados — Engenharia de Controle e Automação, IFMT Campus Cuiabá.
Autor: João Vitor Rodrigues Felippe.

Banco de dados em PostgreSQL 16 para controlar o almoxarifado do Programa de Educação Tutorial (PET): os itens que o grupo tem, onde estão guardados, o que entra por compra, o que sai por baixa e quem está com cada material emprestado.

## Contexto

O PET guarda equipamentos permanentes (osciloscópios, computadores, kits Arduino, Raspberry Pi) e componentes consumíveis (transistores, CIs, LEDs, conectores) que são usados pelos petianos e emprestados a outros discentes para aulas práticas e projetos. Até agora, o controle era feito numa planilha do Excel, com abas separadas para o cadastro dos itens, as entradas, as saídas, o estoque e as compras.

## O problema

A planilha atendia enquanto poucas pessoas a usavam. Com o aumento de itens e de pessoas mexendo nela, começaram a aparecer erros difíceis de perceber.

Os totais dependem de fórmulas que somam um intervalo fixo de linhas. Quando novos lançamentos ficam fora desse intervalo, o total deixa parte das compras de fora, sem nenhum aviso.

As abas são ligadas umas às outras pelo nome do produto, digitado à mão. Um erro de digitação ou um espaço a mais basta para a fórmula não encontrar o item. Além disso, abas copiadas fazem um mesmo lançamento existir num lugar e não no outro, e alguns itens cadastrados nem chegam a aparecer no estoque.

As saídas praticamente não são registradas. Quando um componente queima, quebra ou é consumido, isso não fica anotado, e a quantidade em estoque passa a mostrar só o que entrou, não o que de fato existe.

Também não há controle de empréstimos: não se sabe quem pegou cada material, para quê, quando deve devolver nem em que estado ele voltou. A planilha também não registra onde cada item fica guardado nem quem fez cada lançamento.

Por fim, nada impede um dado errado. É possível digitar uma quantidade negativa, apagar uma linha usada por uma fórmula ou dar baixa em mais unidades do que existem.

## O que o sistema precisa fazer

- Cadastrar cada produto uma única vez, com categoria (consumível ou permanente), local onde fica guardado, estoque mínimo, estoque desejável e custo.
- Registrar as entradas (compras) e as saídas por baixa, com o motivo: queimou, quebrou, foi consumido ou foi perdido.
- Manter o estoque e o nível do estoque (baixo, médio ou alto) atualizados sozinhos a cada entrada ou baixa.
- Registrar empréstimos para petianos e para discentes externos: quem pegou, quais itens, para quê, a data prevista de devolução e a condição em que o material voltou.
- Mostrar a qualquer momento quem está com cada material, os empréstimos atrasados e o que precisa ser comprado.
- Impedir operações inválidas, como emprestar ou dar baixa em mais unidades do que existem ou emprestar para um discente inativo.

## Como o banco resolve

Cada produto é cadastrado uma única vez e recebe um identificador próprio. Entradas, baixas, compras e empréstimos apontam para esse identificador por meio de chaves estrangeiras, e não mais pelo nome digitado. Assim, um produto não pode ser lançado com outro nome nem ficar de fora do estoque.

Os totais e a quantidade disponível de cada item são calculados por consultas SQL sobre todos os registros, sem intervalo de linhas para manter atualizado.

As baixas ganham uma tabela própria, com data, quantidade e motivo. Triggers atualizam o estoque e o nível do estoque a cada entrada ou baixa e recusam uma baixa maior do que a quantidade existente.

Os empréstimos ficam em duas tabelas: uma com o discente, a finalidade e as datas, e outra com os itens emprestados, a data em que cada um voltou e a condição em que voltou. Views mostram quem está com cada material e quais empréstimos estão atrasados.

Cada item tem um local de armazenamento, e cada entrada, baixa ou compra guarda o discente que a registrou. As chaves estrangeiras e as restrições NOT NULL e CHECK impedem lançamentos para produtos ou discentes que não existem, campos obrigatórios vazios e códigos fora da lista, como um motivo de baixa que não existe. Os triggers recusam uma baixa maior do que o estoque e um empréstimo maior do que a quantidade disponível, e a procedure de empréstimo recusa discentes inativos.

## Estrutura do banco

O banco tem 9 tabelas, mostradas no diagrama `tabelas.erd`.

Três delas são tabelas base, que não dependem de nenhuma outra: `discente` guarda quem usa o almoxarifado (petianos e externos, ativos ou não), `local_armazenado` guarda os armários, gaveteiros e bancadas onde os itens ficam, e `categoria_produto` guarda as categorias dos itens e se são consumíveis ou permanentes.

A tabela `produto` é o centro do banco: cada item tem uma categoria, um local, o estoque mínimo, o desejável, a quantidade em estoque, o custo e o nível do estoque.

O que mexe no estoque fica em três tabelas: `entrada` registra as compras que chegaram, `saida_baixa` registra as baixas com o motivo, e `compra_reposicao` registra os pedidos de compra, pendentes, comprados ou recebidos.

Os empréstimos usam `emprestimo`, com o discente, a finalidade, as datas e a situação, e `item_emprestimo`, com os itens de cada empréstimo, a devolução e a condição em que voltaram. `item_emprestimo` liga `emprestimo` e `produto` (relação N:N): um empréstimo pode ter vários itens, e um produto pode estar em vários empréstimos.

`em_estoque` é tudo o que o PET tem, inclusive o que está emprestado. O disponível (em estoque menos o emprestado) é calculado na hora pela view `vw_estoque` e pela função `fn_disponivel`, para nunca ficar desatualizado.

**Dados:** os 139 produtos, as entradas e as 25 compras vêm da planilha do PET. Os discentes, locais, baixas e empréstimos são fictícios, criados para testar o banco.

## Projeto lógico, projeto físico e scripts SQL

- **Projeto lógico:** o diagrama entidade-relacionamento `tabelas.erd`, com as 9 tabelas, seus atributos, as chaves primárias e estrangeiras e os relacionamentos. Ele foi feito com a extensão ERD Editor do VS Code; para ver o diagrama, abra o arquivo no VS Code com a extensão instalada.
- **Projeto físico (DDL):** a primeira parte do `codigo.sql`, com os `CREATE TABLE` nos tipos do PostgreSQL, as chaves primárias e estrangeiras, as restrições NOT NULL e CHECK e os valores padrão.
- **Dados (DML):** a segunda parte do `codigo.sql`, com os `INSERT` de todas as tabelas.
- **Views:** `views.sql`, com `vw_estoque`, `vw_estoque_baixo`, `vw_material_emprestado` e `vw_emprestimos_atrasados`.
- **Functions:** `funcoes_almoxarifado.sql`, com `fn_disponivel`, `fn_buscar_produto`, `fn_quem_esta_com`, `fn_historico_discente` e `fn_baixas_periodo`.
- **Triggers:** `triggers.sql`, com os gatilhos que recalculam o nível do estoque, somam as entradas, descontam as baixas e conferem a quantidade disponível nos empréstimos.
- **Stored procedures:** `procedures.sql`, com `sp_registrar_emprestimo`, `sp_devolver_emprestimo`, `sp_registrar_baixa` e `sp_atualizar_atrasados`.

## Ordem de execução

Os scripts devem ser executados num banco PostgreSQL vazio, nesta ordem:

1. `codigo.sql`
2. `views.sql`
3. `funcoes_almoxarifado.sql`
4. `triggers.sql`
5. `procedures.sql`

A ordem importa: as funções consultam as views, então as views precisam existir antes. Os triggers vêm depois dos `INSERT` do `codigo.sql` porque atualizam o estoque a cada entrada e baixa; se já existissem durante a carga dos dados, o estoque seria contado em dobro.

## Limitações e próximos passos

- O banco não tem login nem permissões por usuário; qualquer pessoa conectada pode alterar os dados.
- Não há histórico de quem alterou cada registro depois de criado.
- O estoque desejável veio da planilha e aceita valores quebrados (1,5 unidade).
- O próximo passo é ligar este banco a uma interface (aplicativo ou página web), para que os petianos registrem empréstimos e baixas sem escrever SQL.
