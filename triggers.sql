-- ---------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------

-- 1. Recalcula o nível do estoque sempre que a quantidade mudar
CREATE OR REPLACE FUNCTION fn_calcular_nivel_estoque()
RETURNS trigger AS $$
BEGIN
    IF NEW.em_estoque < NEW.estoque_minimo THEN
        NEW.nivel_estoque := 'b';
    ELSIF NEW.em_estoque <= NEW.estoque_desejavel THEN
        NEW.nivel_estoque := 'm';
    ELSE
        NEW.nivel_estoque := 'a';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_produto_nivel_estoque
BEFORE INSERT OR UPDATE OF em_estoque, estoque_minimo, estoque_desejavel ON produto
FOR EACH ROW
EXECUTE PROCEDURE fn_calcular_nivel_estoque();


-- 2. Toda entrada soma no estoque do produto
CREATE OR REPLACE FUNCTION fn_entrada_atualiza_estoque()
RETURNS trigger AS $$
BEGIN
    UPDATE produto
    SET em_estoque = em_estoque + NEW.quantidade
    WHERE id = NEW.produto_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_entrada_estoque
AFTER INSERT ON entrada
FOR EACH ROW
EXECUTE PROCEDURE fn_entrada_atualiza_estoque();


-- 3. Toda baixa tira do estoque, mas não deixa baixar mais do que existe
CREATE OR REPLACE FUNCTION fn_baixa_atualiza_estoque()
RETURNS trigger AS $$
DECLARE
    v_estoque INT;
BEGIN
    SELECT em_estoque INTO v_estoque FROM produto WHERE id = NEW.produto_id;

    IF NEW.quantidade > v_estoque THEN
        RAISE EXCEPTION 'Baixa de % unidade(s), mas só há % em estoque', NEW.quantidade, v_estoque;
    END IF;

    UPDATE produto
    SET em_estoque = em_estoque - NEW.quantidade
    WHERE id = NEW.produto_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_saida_baixa_estoque
BEFORE INSERT ON saida_baixa
FOR EACH ROW
EXECUTE PROCEDURE fn_baixa_atualiza_estoque();


-- 4. Não deixa emprestar mais do que está disponível
CREATE OR REPLACE FUNCTION fn_validar_item_emprestimo()
RETURNS trigger AS $$
DECLARE
    v_disponivel INT;
BEGIN
    v_disponivel := fn_disponivel(NEW.produto_id);

    IF NEW.quantidade_emprestada > v_disponivel THEN
        RAISE EXCEPTION 'Só há % unidade(s) disponível(is) desse produto (pedido: %)',
            v_disponivel, NEW.quantidade_emprestada;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_item_emprestimo_validar
BEFORE INSERT ON item_emprestimo
FOR EACH ROW
EXECUTE PROCEDURE fn_validar_item_emprestimo();
