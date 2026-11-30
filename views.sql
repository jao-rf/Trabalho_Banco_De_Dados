-- ---------------------------------------------------------------------
-- Views
-- ---------------------------------------------------------------------

-- 1. Posição completa do estoque: onde está, quanto tem, quanto está emprestado
CREATE OR REPLACE VIEW vw_estoque AS
SELECT p.id,
       p.nome AS produto,
       c.nome_categoria AS categoria,
       CASE WHEN c.consumivel THEN 'Consumível' ELSE 'Permanente' END AS tipo,
       l.nome_local AS local,
       l.compartimento,
       p.em_estoque,
       COALESCE(e.emprestado, 0)::INT AS emprestado,
       (p.em_estoque - COALESCE(e.emprestado, 0))::INT AS disponivel,
       p.estoque_minimo,
       p.estoque_desejavel,
       CASE p.nivel_estoque WHEN 'b' THEN 'Baixo' WHEN 'm' THEN 'Médio' ELSE 'Alto' END AS nivel,
       p.custo_unitario,
       p.em_estoque * COALESCE(p.custo_unitario, 0) AS valor_em_estoque
FROM produto p
INNER JOIN categoria_produto c ON c.id = p.categoria_produto_id
INNER JOIN local_armazenado l ON l.id = p.local_armazenado_id
LEFT JOIN (SELECT produto_id, SUM(quantidade_emprestada) AS emprestado
           FROM item_emprestimo
           WHERE data_devolucao IS NULL
           GROUP BY produto_id) e ON e.produto_id = p.id
WHERE p.ativo;

-- 2. O que está abaixo do mínimo, quanto falta para o desejável e quanto já foi pedido
CREATE OR REPLACE VIEW vw_estoque_baixo AS
SELECT v.id,
       v.produto,
       v.categoria,
       v.em_estoque,
       v.estoque_minimo,
       v.estoque_desejavel,
       CEIL(v.estoque_desejavel - v.em_estoque)::INT AS falta_para_desejavel,
       COALESCE(cp.ja_pedido, 0) AS ja_pedido
FROM vw_estoque v
LEFT JOIN (SELECT produto_id, SUM(quantidade) AS ja_pedido
           FROM compra_reposicao
           WHERE status_compra IN ('p', 'c')
           GROUP BY produto_id) cp ON cp.produto_id = v.id
WHERE v.em_estoque < v.estoque_minimo
ORDER BY v.categoria, v.produto;

-- 3. Quem está com cada material agora (itens ainda não devolvidos)
CREATE OR REPLACE VIEW vw_material_emprestado AS
SELECT e.id AS emprestimo_id,
       i.id AS item_id,
       d.nome AS discente,
       CASE WHEN d.petiano THEN 'Petiano' ELSE 'Externo' END AS vinculo,
       d.telefone,
       p.nome AS produto,
       i.quantidade_emprestada AS quantidade,
       e.finalidade,
       e.data_emprestimo,
       e.data_prevista_devolucao,
       GREATEST(CURRENT_DATE - e.data_prevista_devolucao, 0) AS dias_atraso
FROM item_emprestimo i
INNER JOIN emprestimo e ON e.id = i.emprestimo_id
INNER JOIN discente d ON d.id = e.discente_id
INNER JOIN produto p ON p.id = i.produto_id
WHERE i.data_devolucao IS NULL
ORDER BY e.data_prevista_devolucao, d.nome;

-- 4. Só os atrasados
CREATE OR REPLACE VIEW vw_emprestimos_atrasados AS
SELECT *
FROM vw_material_emprestado
WHERE dias_atraso > 0;
