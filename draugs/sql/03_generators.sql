-- 03_generators.sql : testa datu ģenerators.
-- Katrs dokuments tiek veidots no dbms_random ar sākumvērtību = dokumenta numurs, tāpēc
-- XML un JSON versija ar vienu numuru satur tieši tos pašus datus (svarīgi salīdzinājumam).
create or replace package DATI as
  function PRODUKTS_XML(i pls_integer) return clob;
  function PRODUKTS_JSON(i pls_integer) return clob;
  function PASUTIJUMS_XML(i pls_integer) return clob;
  function PASUTIJUMS_JSON(i pls_integer) return clob;
  function CENA(p pls_integer) return number;
end DATI;
/
create or replace package body DATI as

  type t_saraksts is table of varchar2(40);
  KATEG   t_saraksts := t_saraksts('Elektronika','Mājsaimniecība','Sports','Grāmatas','Apģērbs','Rotaļlietas');
  RAZOT   t_saraksts := t_saraksts('Nordtek','Baltix','Kvant','Lumo','Vento','Arka','Dzintars','Polaris');
  VALSTS  t_saraksts := t_saraksts('LV','LT','EE','DE','PL','CN','LV','FI');
  VIETAS  t_saraksts := t_saraksts('Rīga','Liepāja','Daugavpils');
  KRASAS  t_saraksts := t_saraksts('melna','balta','sarkana','zila','zaļa','pelēka');
  MATER   t_saraksts := t_saraksts('plastmasa','metāls','koks','kokvilna','stikls');
  VARDI   t_saraksts := t_saraksts('Jānis','Anna','Pēteris','Laura','Mārtiņš','Elīza','Andris','Līga','Roberts','Kristīne');
  UZVARDI t_saraksts := t_saraksts('Bērziņš','Ozola','Kalniņš','Liepa','Krūmiņš','Zariņa','Vītols','Egle','Jansons','Priede');
  PILSETAS t_saraksts := t_saraksts('Rīga','Rīga','Rīga','Liepāja','Daugavpils','Jelgava','Ventspils','Valmiera');
  STATUSI t_saraksts := t_saraksts('piegādāts','piegādāts','piegādāts','nosūtīts','apmaksāts','jauns','atcelts');
  PIEGVEIDI t_saraksts := t_saraksts('kurjers','pakomāts','pakomāts','veikals');
  IELAS   t_saraksts := t_saraksts('Brīvības iela','Lāčplēša iela','Raiņa bulvāris','Liela iela','Skolas iela','Dzirnavu iela');

  function NOUN(k pls_integer, j pls_integer) return varchar2 is
  begin
    return case k
      when 1 then case j when 0 then 'Austiņas' when 1 then 'Viedpulkstenis' when 2 then 'Monitors' else 'Tastatūra' end
      when 2 then case j when 0 then 'Tējkanna' when 1 then 'Blenderis' when 2 then 'Putekļsūcējs' else 'Gludeklis' end
      when 3 then case j when 0 then 'Velosipēda ķivere' when 1 then 'Jogas paklājs' when 2 then 'Hanteles' else 'Mugursoma' end
      when 4 then case j when 0 then 'Romāns' when 1 then 'Pavārgrāmata' when 2 then 'Mācību grāmata' else 'Ceļvedis' end
      when 5 then case j when 0 then 'Jaka' when 1 then 'Džemperis' when 2 then 'Cepure' else 'Šalle' end
      else        case j when 0 then 'Konstruktors' when 1 then 'Puzle' when 2 then 'Galda spēle' else 'Lelle' end
    end;
  end;

  function R(a number, b number) return pls_integer is      -- vesels gadījuma skaitlis [a; b]
  begin
    return trunc(dbms_random.value(a, b + 1));
  end;

  function N2(x number) return varchar2 is                   -- skaitlis ar 2 zīmēm aiz punkta
  begin
    return to_char(x, 'FM999990.00', 'NLS_NUMERIC_CHARACTERS=''.,''');
  end;

  -- produkta cena ir deterministiska funkcija no numura, lai pasūtījuma rindās būtu īstā cena
  function CENA(p pls_integer) return number is
  begin
    return round(2.99 + mod(p * 7919, 39700) / 100, 2);
  end;

  -- kopīgie produkta dati (ģenerēti vienādi XML un JSON variantam)
  procedure PRODUKTA_DATI(i pls_integer, kat out pls_integer, nos out varchar2, raz out pls_integer,
                          aktivs out boolean) is
  begin
    dbms_random.seed(i);
    kat := mod(i - 1, 6) + 1;
    raz := R(1, 8);
    nos := RAZOT(raz) || ' ' || NOUN(kat, R(0, 3)) || ' ' || chr(65 + R(0, 25)) || to_char(R(100, 999));
    aktivs := mod(i, 10) <> 0;
  end;

  function PRODUKTS_XML(i pls_integer) return clob is
    kat pls_integer; nos varchar2(100); raz pls_integer; akt boolean; x clob; n pls_integer;
  begin
    PRODUKTA_DATI(i, kat, nos, raz, akt);
    x := '<produkts kods="P' || lpad(i, 4, '0') || '" aktivs="' || case when akt then 'true' else 'false' end || '">'
      || '<nosaukums>' || nos || '</nosaukums>'
      || '<kategorija>' || KATEG(kat) || '</kategorija>'
      || '<razotajs valsts="' || VALSTS(raz) || '">' || RAZOT(raz) || '</razotajs>'
      || '<cena valuta="EUR">' || N2(CENA(i)) || '</cena><noliktava>';
    n := R(1, 3);
    for j in 1 .. n loop
      x := x || '<atlikums vieta="' || VIETAS(j) || '">' || R(0, 40) || '</atlikums>';
    end loop;
    x := x || '</noliktava><ipasibas>';
    x := x || '<ipasiba nosaukums="Krāsa">' || KRASAS(R(1, 6)) || '</ipasiba>';
    x := x || '<ipasiba nosaukums="Garantija">' || (R(1, 3) * 12) || ' mēn.</ipasiba>';
    if R(0, 1) = 1 then
      x := x || '<ipasiba nosaukums="Materiāls">' || MATER(R(1, 5)) || '</ipasiba>';
    end if;
    return x || '</ipasibas></produkts>';
  end;

  function PRODUKTS_JSON(i pls_integer) return clob is
    kat pls_integer; nos varchar2(100); raz pls_integer; akt boolean; x clob; n pls_integer;
  begin
    PRODUKTA_DATI(i, kat, nos, raz, akt);
    x := '{"kods":"P' || lpad(i, 4, '0') || '","aktivs":' || case when akt then 'true' else 'false' end
      || ',"nosaukums":"' || nos || '","kategorija":"' || KATEG(kat) || '"'
      || ',"razotajs":{"nosaukums":"' || RAZOT(raz) || '","valsts":"' || VALSTS(raz) || '"}'
      || ',"cena":{"summa":' || N2(CENA(i)) || ',"valuta":"EUR"},"noliktava":[';
    n := R(1, 3);
    for j in 1 .. n loop
      x := x || case when j > 1 then ',' end || '{"vieta":"' || VIETAS(j) || '","atlikums":' || R(0, 40) || '}';
    end loop;
    x := x || '],"ipasibas":[';
    x := x || '{"nosaukums":"Krāsa","vertiba":"' || KRASAS(R(1, 6)) || '"}';
    x := x || ',{"nosaukums":"Garantija","vertiba":"' || (R(1, 3) * 12) || ' mēn."}';
    if R(0, 1) = 1 then
      x := x || ',{"nosaukums":"Materiāls","vertiba":"' || MATER(R(1, 5)) || '"}';
    end if;
    return x || ']}';
  end;

  -- kopīgie pasūtījuma dati
  procedure PASUT_DATI(i pls_integer, stat out varchar2, dat out date, kid out pls_integer,
                       pieg out varchar2, adr out varchar2, pcena out number, pils out varchar2) is
  begin
    dbms_random.seed(100000 + i);
    stat  := STATUSI(R(1, 7));
    dat   := date '2025-01-01' + R(0, 700);
    kid   := R(1, 800);
    pils  := PILSETAS(mod(kid, 8) + 1);
    pieg  := PIEGVEIDI(R(1, 4));
    adr   := IELAS(R(1, 6)) || ' ' || R(1, 120) || ', ' || pils;
    pcena := case pieg when 'kurjers' then 4.99 when 'pakomāts' then 2.99 else 0 end;
  end;

  function PASUTIJUMS_XML(i pls_integer) return clob is
    stat varchar2(20); dat date; kid pls_integer; pieg varchar2(20); adr varchar2(80); pcena number;
    pils varchar2(30); x clob; n pls_integer; p pls_integer; d pls_integer; summa number;
  begin
    PASUT_DATI(i, stat, dat, kid, pieg, adr, pcena, pils);
    x := '<pasutijums nr="' || (100000 + i) || '" statuss="' || stat || '">'
      || '<datums>' || to_char(dat, 'YYYY-MM-DD') || '</datums>'
      || '<klients id="K' || lpad(kid, 4, '0') || '"><vards>' || VARDI(mod(kid, 10) + 1) || '</vards>'
      || '<uzvards>' || UZVARDI(mod(kid * 7, 10) + 1) || '</uzvards>'
      || '<epasts>klients' || kid || '@pasts.lv</epasts><pilseta>' || pils || '</pilseta></klients>'
      || '<piegade veids="' || pieg || '"><adrese>' || adr || '</adrese><cena>' || N2(pcena) || '</cena></piegade><rindas>';
    summa := pcena;
    n := R(1, 5);
    for j in 1 .. n loop
      p := R(1, 300); d := R(1, 4);
      x := x || '<rinda produkts="P' || lpad(p, 4, '0') || '" daudzums="' || d || '" cena="' || N2(CENA(p)) || '"/>';
      summa := summa + d * CENA(p);
    end loop;
    return x || '</rindas><summa>' || N2(summa) || '</summa></pasutijums>';
  end;

  function PASUTIJUMS_JSON(i pls_integer) return clob is
    stat varchar2(20); dat date; kid pls_integer; pieg varchar2(20); adr varchar2(80); pcena number;
    pils varchar2(30); x clob; n pls_integer; p pls_integer; d pls_integer; summa number;
  begin
    PASUT_DATI(i, stat, dat, kid, pieg, adr, pcena, pils);
    x := '{"nr":' || (100000 + i) || ',"statuss":"' || stat || '","datums":"' || to_char(dat, 'YYYY-MM-DD') || '"'
      || ',"klients":{"id":"K' || lpad(kid, 4, '0') || '","vards":"' || VARDI(mod(kid, 10) + 1) || '"'
      || ',"uzvards":"' || UZVARDI(mod(kid * 7, 10) + 1) || '","epasts":"klients' || kid || '@pasts.lv"'
      || ',"pilseta":"' || pils || '"}'
      || ',"piegade":{"veids":"' || pieg || '","adrese":"' || adr || '","cena":' || N2(pcena) || '},"rindas":[';
    summa := pcena;
    n := R(1, 5);
    for j in 1 .. n loop
      p := R(1, 300); d := R(1, 4);
      x := x || case when j > 1 then ',' end
             || '{"produkts":"P' || lpad(p, 4, '0') || '","daudzums":' || d || ',"cena":' || N2(CENA(p)) || '}';
      summa := summa + d * CENA(p);
    end loop;
    return x || '],"summa":' || N2(summa) || '}';
  end;

end DATI;
/
