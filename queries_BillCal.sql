
-- create
CREATE TABLE PlanDetail (
    PlanID INT PRIMARY KEY,
    PlanName VARCHAR(50),
    UsageRateSlabs TEXT,
    `Usage` INT,
    BillValue DECIMAL(10, 2)
);

-- insert
LOAD DATA INFILE '/path/to/file.csv'
INTO TABLE PlanDetail
FIELDS TERMINATED BY ',' 
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(PlanId, PlanName, UsageRateSlabs, `Usage`, @bill_var)
SET BillValue = NULLIF(@bill_var, '');



-- debugger logs
CREATE TABLE DebugLog (
    id INT AUTO_INCREMENT PRIMARY KEY,
    message TEXT
);

DELIMITER //

CREATE PROCEDURE Debug(IN msg TEXT)
BEGIN
    INSERT INTO DebugLog (message) VALUES (msg);
END //

DELIMITER ;



-- stored procedure
DELIMITER //

CREATE PROCEDURE CalculateBill(IN pID INT)
BEGIN
    DECLARE pName VARCHAR(50);
    DECLARE pSlabs TEXT;
    DECLARE pUsage INT;
    DECLARE slab TEXT;
    DECLARE slabQty INT;
    DECLARE slabRate DECIMAL(10, 2);
    DECLARE remainingUsage INT;
    DECLARE bill DECIMAL(10,2);
    DECLARE notFound INT DEFAULT FALSE;
    DECLARE msg VARCHAR(100);
    
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET notFound = TRUE ;

    SELECT PlanName, UsageRateSlabs, `Usage` INTO pName, pSlabs, pUsage FROM PlanDetail WHERE PlanID = pID;
    IF notFound THEN
      SET msg = CONCAT('PlanID not found! ', pID);
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = msg;
    END IF;
    
    CALL Debug(CONCAT('CALCULTAION START PlanID: ', pID));
    
    SET remainingUsage = pUsage;
    SET bill = 0;
    
    WHILE LENGTH(pSlabs) > 0 AND remainingUsage > 0 DO
      CALL Debug(CONCAT('Before update pSlabs: ' , pSlabs));
      
      SET slab = SUBSTRING_INDEX(pSlabs, '|', 1);
      SET pSlabs = IF(INSTR(pSlabs, '|') > 0, SUBSTRING(pSlabs FROM INSTR(pSlabs, '|') + 1), '');
      
      CALL Debug(CONCAT('After update pSlabs: ', pSlabs));
      CALL Debug(CONCAT('current slab: ', slab));
      
      SET slabQty = CAST(SUBSTRING_INDEX(slab, ',', 1) AS UNSIGNED);
      SET slabRate = CAST(SUBSTRING_INDEX(slab, ',', -1) AS DECIMAL(10,2));
      
      CALL Debug(CONCAT('slabQty: ', slabQty, '  slabRate: ', slabRate, ' remainingUsage: ', remainingUsage));
      
      
      IF remainingUsage > slabQty THEN
        SET bill = bill + (slabQty * slabRate);
        SET remainingUsage = remainingUsage - slabQty;
      ELSE
        SET bill = bill + (remainingUsage * slabRate);
        SET remainingUsage = 0;
      END IF;
    
      
      CALL Debug(CONCAT('Total BILL: ', bill));
      CALL Debug('\n');
    END WHILE;
    
    IF remainingUsage > 0 THEN
        SET msg = CONCAT('ERROR: UsageRateSlabs exhaused remainingUsage: ', remainingUsage, ' for PlanID: ', pID);
        CALL Debug(msg);
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = msg;
    END IF;
    
    CALL Debug(CONCAT('CALCULTAION END PlanID: ', pID));
    CALL Debug('\n');
    UPDATE PlanDetail SET BillValue = bill WHERE PlanID = pID;
END //


CREATE PROCEDURE CalculateBills()
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE pID INT;
    DECLARE cur CURSOR FOR SELECT PlanID FROM PlanDetail;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
    
    OPEN cur;
    read_loop: LOOP
      FETCH cur INTO pID;
      IF done THEN
        LEAVE read_loop;
      END IF;
        
      CALL CalculateBill(pId);
    END LOOP;
    CLOSE cur;
    
END //

DELIMITER ;



-- call stored procedure
TRUNCATE TABLE DebugLog;
SELECT * FROM PlanDetail;
CALL CalculateBills();
-- CALL CalculateBill(5);

--
SELECT * FROM PlanDetail;
SELECT * FROM DebugLog;


