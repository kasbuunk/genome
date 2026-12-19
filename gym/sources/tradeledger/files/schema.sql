-- Backend tables as they are today (SQLite copy of the server backend).
CREATE TABLE Customers (CustID INTEGER PRIMARY KEY, Name TEXT NOT NULL, Country TEXT, CreditLimit REAL DEFAULT 0, Active INTEGER NOT NULL, Notes TEXT);
CREATE TABLE Products (SKU TEXT PRIMARY KEY, Descr TEXT, Price REAL NOT NULL, Stock INTEGER NOT NULL, VatCode TEXT);
CREATE TABLE Orders (OrderID INTEGER PRIMARY KEY AUTOINCREMENT, CustID INTEGER, OrderDate TEXT, Status TEXT, Ref TEXT, Total REAL);
CREATE TABLE OrderLines (LineID INTEGER PRIMARY KEY AUTOINCREMENT, OrderID INTEGER, SKU TEXT, Qty INTEGER, UnitPrice REAL, Discount INTEGER, LineTotal REAL);
CREATE TABLE Payments (PayID INTEGER PRIMARY KEY AUTOINCREMENT, CustID INTEGER, PayDate TEXT, Amount REAL, Ref TEXT);
-- Access front end: Yes/No fields are stored as -1 / 0. Amounts are in euros.
