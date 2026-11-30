-- ---------------------------------------------------------------------
-- Funções
-- ---------------------------------------------------------------------

-- 1. Quantas unidades de um produto estão disponíveis agora.
--    Ex.: SELECT fn_disponivel(10);
CREATE OR REPLACE FUNCTION fn_disponivel(p_produto_id INT)
RETURNS INT AS $$
    SELECT p.em_estoque - COALESCE((SELECT SUM(i.quantidade_emprestada)
                                    FROM item_emprestimo i
                                    WHERE i.produto_id = p.id
                                      AND i.data_devolucao IS NULL), 0)::INT
    FROM produto p
    WHERE p.id = p_produto_id;
$$ LANGUAGE sql;

-- 2. Onde está um produto e quanto tem (busca por pedaço do nome).
--    Ex.: SELECT * FROM fn_buscar_produto('multimetro');
CREATE OR REPLACE FUNCTION fn_buscar_produto(p_texto VARCHAR)
RETURNS TABLE (id INT, produto VARCHAR, categoria VARCHAR, local VARCHAR, compartimento VARCHAR,
               em_estoque INT, emprestado INT, disponivel INT, nivel TEXT) AS $$
    SELECT v.id, v.produto, v.categoria, v.local, v.compartimento,
           v.em_estoque, v.emprestado, v.disponivel, v.nivel
    FROM vw_estoque v
    WHERE v.produto ILIKE '%' || p_texto || '%'
    ORDER BY v.produto;
$$ LANGUAGE sql;

-- 3. Quem está com um produto agora.
--    Ex.: SELECT * FROM fn_quem_esta_com('esp32');
CREATE OR REPLACE FUNCTION fn_quem_esta_com(p_texto VARCHAR)
RETURNS TABLE (produto VARCHAR, discente VARCHAR, vinculo TEXT, telefone VARCHAR, quantidade INT,
               data_emprestimo DATE, data_prevista_devolucao DATE, dias_atraso INT) AS $$
    SELECT m.produto, m.discente, m.vinculo, m.telefone, m.quantidade,
           m.data_emprestimo, m.data_prevista_devolucao, m.dias_atraso
    FROM vw_material_emprestado m
    WHERE m.produto ILIKE '%' || p_texto || '%';
$$ LANGUAGE sql;

-- 4. Tudo que um discente já pegou (busca por nome ou matrícula).
--    Ex.: SELECT * FROM fn_historico_discente('mariana');
CREATE OR REPLACE FUNCTION fn_historico_discente(p_texto VARCHAR)
RETURNS TABLE (discente VARCHAR, matricula VARCHAR, emprestimo_id INT, finalidade VARCHAR,
               data_emprestimo DATE, data_prevista_devolucao DATE, produto VARCHAR,
               quantidade INT, data_devolucao DATE, condicao TEXT) AS $$
    SELECT d.nome, d.matricula, e.id, e.finalidade, e.data_emprestimo, e.data_prevista_devolucao,
           p.nome, i.quantidade_emprestada, i.data_devolucao,
           CASE WHEN i.data_devolucao IS NULL THEN 'Não devolvido'
                WHEN i.condicao_devolucao = 'b' THEN 'Bom'
                WHEN i.condicao_devolucao = 'r' THEN 'Ruim'
                ELSE 'Precisa de reparo' END
    FROM discente d
    INNER JOIN emprestimo e ON e.discente_id = d.id
    INNER JOIN item_emprestimo i ON i.emprestimo_id = e.id
    INNER JOIN produto p ON p.id = i.produto_id
    WHERE d.nome ILIKE '%' || p_texto || '%'
       OR d.matricula = p_texto
    ORDER BY e.data_emprestimo DESC, p.nome;
$$ LANGUAGE sql;

-- 5. O que saiu por baixa num período e quanto isso custou.
--    Ex.: SELECT * FROM fn_baixas_periodo('2026-08-01', '2026-11-30');
CREATE OR REPLACE FUNCTION fn_baixas_periodo(p_inicio DATE, p_fim DATE)
RETURNS TABLE (produto VARCHAR, motivo TEXT, quantidade BIGINT, valor_perdido NUMERIC) AS $$
    SELECT p.nome,
           CASE s.motivo_baixa WHEN 'q' THEN 'Queimou' WHEN 'b' THEN 'Quebrou'
                               WHEN 'c' THEN 'Consumido' ELSE 'Perda' END,
           SUM(s.quantidade),
           ROUND(SUM(s.quantidade * COALESCE(p.custo_unitario, 0)), 2)
    FROM saida_baixa s
    INNER JOIN produto p ON p.id = s.produto_id
    WHERE s.data_de_saida BETWEEN p_inicio AND p_fim
    GROUP BY p.nome, s.motivo_baixa
    ORDER BY 4 DESC, 1;
$$ LANGUAGE sql;
