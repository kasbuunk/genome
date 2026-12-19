SELECT c.CustID, c.Name,
       Nz(Sum(IIf(o.Status<>'CANCELLED', o.Total, 0)),0) - Nz((SELECT Sum(Amount) FROM Payments p WHERE p.CustID=c.CustID),0) AS Balance
FROM Customers c LEFT JOIN Orders o ON o.CustID = c.CustID
GROUP BY c.CustID, c.Name;
