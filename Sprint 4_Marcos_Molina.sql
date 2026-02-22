############################
# NIVELL 1
# Descàrrega els arxius CSV, estudia'ls i dissenya una base de dades amb un esquema d'estrella que contingui, 
# almenys 4 taules de les quals puguis realitzar les següents consultes: 

# Creem la base de dades
CREATE DATABASE Sprint_4;

USE Sprint_4;

# Creem les diferents taules
CREATE TABLE users (
	id INT PRIMARY KEY,
    name VARCHAR(100),
    surname VARCHAR(100),
    phone VARCHAR(100),
    email VARCHAR(100),
    birth_date DATE,
    country VARCHAR(100),
    city VARCHAR(100),
    postal_code VARCHAR(100),
    address VARCHAR(100)
);

CREATE TABLE companies (
	company_id VARCHAR(20) PRIMARY KEY,
    company_name VARCHAR(100),
    phone VARCHAR(100),
    email VARCHAR(100),
    country VARCHAR(100),
    website VARCHAR(100)
);

CREATE TABLE credit_cards (
	id VARCHAR(20) PRIMARY KEY,
    user_id INT,
    iban VARCHAR(100),
    pan VARCHAR(100),
    pin VARCHAR(10),
    cvv VARCHAR(10),
    track1 VARCHAR(100),
    track2 VARCHAR(100),
    expiring_date DATE
);

CREATE TABLE transactions (
	id VARCHAR(100) PRIMARY KEY,
    car_id VARCHAR(100),
    business_id VARCHAR(100),
    timestamp TIMESTAMP,
    amount DECIMAL(10, 2),
    declined TINYINT(1),
    product_ids VARCHAR(100),
    user_id INT,
    lat FLOAT,
    longitude FLOAT
);

# Configuració per a poder carregar els arxius csv desde qualsevol localització
SHOW VARIABLES LIKE 'local_infile';
SET GLOBAL local_infile = 1;
SHOW VARIABLES LIKE 'secure_file_priv';

# Carreguem a les taules els diferents registres dels arxius csv i fem les conversions necessàries
LOAD DATA
INFILE 'C:\\mysql-files\\american_users.csv'
INTO TABLE users
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(id, name, surname, phone, email, @birth_date_csv, country, city, postal_code, address)
SET birth_date = STR_TO_DATE(@birth_date_csv, '%b %e, %Y');

LOAD DATA
INFILE 'C:\\mysql-files\\european_users.csv'
INTO TABLE users
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(id, name, surname, phone, email, @birth_date_csv, country, city, postal_code, address)
SET birth_date = STR_TO_DATE(@birth_date_csv, '%b %e, %Y');

LOAD DATA
INFILE 'C:\\mysql-files\\companies.csv'
INTO TABLE companies
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA
INFILE 'C:\\mysql-files\\credit_cards.csv'
INTO TABLE credit_cards
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(id, user_id, iban, pan, pin, cvv, track1, track2, @expiring_date_csv)
SET expiring_date = STR_TO_DATE(@expiring_date_csv, '%m/%d/%y');

LOAD DATA
INFILE 'C:\\mysql-files\\transactions.csv'
INTO TABLE transactions
FIELDS TERMINATED BY ';'
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

# Creem totes les foreign keys i relacions entre taules:
ALTER TABLE transactions
ADD CONSTRAINT fk_transactions_users
	FOREIGN KEY (user_id)  
	REFERENCES users(id),
ADD CONSTRAINT fk_transactions_companies
	FOREIGN KEY (business_id)  
	REFERENCES companies(company_id),
ADD CONSTRAINT fk_transactions_credit_cards
	FOREIGN KEY (car_id)  
	REFERENCES credit_cards(id);

# EXERCICI 1: Realitza una subconsulta que mostri tots els usuaris amb més de 80 transaccions utilitzant almenys 2 taules. 
SELECT *
FROM users u
WHERE EXISTS (
    SELECT 1
    FROM transactions t
    WHERE t.user_id = u.id
    GROUP BY t.user_id
    HAVING COUNT(*) > 80
);

# EXERCICI 2: Mostra la mitjana d'amount per IBAN de les targetes de crèdit a la companyia Donec Ltd, utilitza almenys 2 taules. 
SELECT c.company_name AS nom_companyia, cc.iban AS IBAN_targeta, AVG(t.amount) AS mitjana_import
FROM transactions t
JOIN credit_cards cc ON t.car_id = cc.id
JOIN companies c 	 ON t.business_id = c.company_id
WHERE c.company_name = 'Donec Ltd'
GROUP BY cc.iban
ORDER BY AVG(t.amount) DESC;

############################

# NIVELL 2
# Crea una nova taula que reflecteixi l'estat de les targetes de crèdit basat en si les tres últimes transaccions han estat declinades aleshores és inactiu, 
# si almenys una no és rebutjada aleshores és actiu. Partint d’aquesta taula respon: 
CREATE TABLE estat_targetes AS
WITH classificar_per_targeta AS (
    SELECT car_id, declined,
        ROW_NUMBER() OVER (					#asigna:  rn = 1 --> transacció més recent, rn = 2 --> segona més recent, rn = 3 --> tercera més recent
            PARTITION BY car_id				#reinicia la numeració per a cada targeta
            ORDER BY timestamp DESC			#ordenem de més a menys recent
        ) AS rn
    FROM transactions
),
tres_ultimes AS (														
    SELECT car_id, SUM(declined) AS recompte_declined				#fem el recompte per saber quantes de les tres últimes han estat declinades
    FROM classificar_per_targeta
    WHERE rn <= 3													#ens quedem només amb les tres últimes transaccions
    GROUP BY car_id
)
SELECT car_id,
    CASE
        WHEN recompte_declined = 3 THEN 'Inactiva'					#totes les targetes amb menys de 3 transaccions, es consideraran actives, ja que el recompte mai pot arribar a ser 3
        ELSE 'Activa'
    END AS estat
FROM tres_ultimes;

#EXERCICI 1: Quantes targetes estan actives? 
SELECT COUNT(et.car_id) AS targetes_actives
FROM estat_targetes et
WHERE estat = 'Activa';


############################

# NIVELL 3
# Crea una taula amb la qual puguem unir les dades del nou arxiu products.csv amb la base de dades creada, tenint en compte que des de transaction tens product_ids. 
# Genera la següent consulta:

CREATE TABLE products (
	id INT PRIMARY KEY,
    product_name VARCHAR(100),
    price DECIMAL(10, 2),
    colour VARCHAR(100),
    weight VARCHAR(100),
    warehouse_id VARCHAR(100)
);

LOAD DATA
INFILE 'C:\\mysql-files\\products.csv'
INTO TABLE products
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(id, product_name, @price_csv, colour, weight, warehouse_id)
SET price = REPLACE(@price_csv, '$', '');

CREATE TABLE transactions_products (
	transactions_products_id INT AUTO_INCREMENT PRIMARY KEY,
    transaction_id VARCHAR(100),
    product_id INT,
	FOREIGN KEY (transaction_id) REFERENCES transactions(id),
    FOREIGN KEY (product_id) REFERENCES products(id),
    UNIQUE (transaction_id, product_id)
);

INSERT INTO transactions_products (transaction_id, product_id)
SELECT t.id, CAST(j.product_id AS UNSIGNED)
FROM transactions t
JOIN JSON_TABLE(
    CONCAT('[', REPLACE(t.product_ids, ' ', ''), ']'),
    '$[*]' COLUMNS (
        product_id VARCHAR(10) PATH '$'
    )
) j;

# EXERCICI 1: Necessitem conèixer el nombre de vegades que s'ha venut cada producte.
SELECT tp.product_id AS id_producte, p.product_name AS nom_producte, COUNT(tp.transaction_id) AS vendes
FROM transactions_products tp
JOIN products p 	ON tp.product_id = p.id
JOIN transactions t ON tp.transaction_id = t.id
WHERE t.declined = 0
GROUP BY tp.product_id
ORDER BY COUNT(tp.transaction_id) DESC;