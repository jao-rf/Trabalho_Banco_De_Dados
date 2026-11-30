-- ---------------------------------------------------------------------
-- Procedures
-- ---------------------------------------------------------------------

-- 1. Abre um empréstimo já com o primeiro item.
--    Discente inativo não pode pegar material.
--    O trigger 4 bloqueia se pedir mais do que está disponível.
--    Ex.: CALL sp_registrar_emprestimo(6, 10, 2, 'Prática de Microcontroladores', 7);
CREATE OR REPLACE PROCEDURE sp_registrar_emprestimo(
    p_discente_id INT,
    p_produto_id INT,
    p_quantidade INT,
    p_finalidade VARCHAR(80),
    p_dias INT DEFAULT 7
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_emprestimo_id INT;
BEGIN
    IF NOT (SELECT ativo FROM discente WHERE id = p_discente_id) THEN
        RAISE EXCEPTION 'O discente % está inativo e não pode pegar material emprestado', p_discente_id;
    END IF;

    INSERT INTO emprestimo (discente_id, finalidade, data_emprestimo, data_prevista_devolucao, status_emprestimo)
    VALUES (p_discente_id, p_finalidade, CURRENT_DATE, CURRENT_DATE + p_dias, 'a')
    RETURNING id INTO v_emprestimo_id;

    INSERT INTO item_emprestimo (produto_id, emprestimo_id, quantidade_emprestada, condicao_devolucao)
    VALUES (p_produto_id, v_emprestimo_id, p_quantidade, NULL); -- condição só é preenchida na devolução

    RAISE NOTICE 'Empréstimo % registrado', v_emprestimo_id;
END;
$$;

-- 2. Devolve todos os itens de um empréstimo e fecha o empréstimo ('d').
--    Condição: b - bom, r - ruim, p - precisa de reparo.
--    Ex.: CALL sp_devolver_emprestimo(7);  ou  CALL sp_devolver_emprestimo(7, 'p');
CREATE OR REPLACE PROCEDURE sp_devolver_emprestimo(
    p_emprestimo_id INT,
    p_condicao CHAR(1) DEFAULT 'b'
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE item_emprestimo
    SET data_devolucao = CURRENT_DATE,
        condicao_devolucao = p_condicao
    WHERE emprestimo_id = p_emprestimo_id AND data_devolucao IS NULL;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'O empréstimo % não tem itens pendentes', p_emprestimo_id;
    END IF;

    UPDATE emprestimo SET status_emprestimo = 'd' WHERE id = p_emprestimo_id;
END;
$$;

-- 3. Registra uma baixa (q - queimou, b - quebrou, c - consumido, p - perda).
--    O trigger 3 tira do estoque e o trigger 1 recalcula o nível.
--    Ex.: CALL sp_registrar_baixa(136, 1, 1, 'q', 'Queimou no teste do braço robótico');
CREATE OR REPLACE PROCEDURE sp_registrar_baixa(
    p_produto_id INT,
    p_discente_id INT,
    p_quantidade INT,
    p_motivo CHAR(1),
    p_descricao VARCHAR(100)
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO saida_baixa (produto_id, discente_id, data_de_saida, descricao, quantidade, motivo_baixa)
    VALUES (p_produto_id, p_discente_id, CURRENT_DATE, p_descricao, p_quantidade, p_motivo);
END;
$$;

-- 4. Marca como atrasados ('t') os empréstimos abertos que já venceram.
--    Ex.: CALL sp_atualizar_atrasados();
CREATE OR REPLACE PROCEDURE sp_atualizar_atrasados()
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE emprestimo
    SET status_emprestimo = 't'
    WHERE status_emprestimo = 'a'
      AND data_prevista_devolucao < CURRENT_DATE;
END;
$$;
