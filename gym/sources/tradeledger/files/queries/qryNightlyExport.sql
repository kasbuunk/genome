-- feeds the nightly export; the macro passes today's date
SELECT o.CustID, o.OrderID, o.OrderDate, c.Name, o.Total, o.Status
FROM Orders o INNER JOIN Customers c ON c.CustID = o.CustID
WHERE CDate(o.OrderDate) = [pDate] AND o.Status <> 'CANCELLED'
ORDER BY o.OrderID;
