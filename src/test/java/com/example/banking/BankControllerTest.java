package com.example.banking;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

class BankControllerTest {

    private BankController controller;

    @BeforeEach
    void setUp() {
        controller = new BankController();
    }

    @SuppressWarnings("unchecked")
    private List<BankController.Account> accounts() {
        return (List<BankController.Account>) controller.dashboard().get("accounts");
    }

    @SuppressWarnings("unchecked")
    private List<BankController.Activity> activity() {
        return (List<BankController.Activity>) controller.dashboard().get("activity");
    }

    private BigDecimal balance(String id) {
        return accounts().stream().filter(a -> a.id().equals(id)).findFirst().orElseThrow().balance();
    }

    private BankController.Transfer transfer(String from, String to, String amount) {
        return new BankController.Transfer(from, to, new BigDecimal(amount));
    }

    @Test
    void dashboardShowsTwoSeededAccounts() {
        assertThat(accounts()).extracting(BankController.Account::id).containsExactly("everyday", "savings");
        assertEquals(new BigDecimal("84500.00"), balance("everyday"));
        assertEquals(new BigDecimal("150000.00"), balance("savings"));
    }

    @Test
    void transferMovesMoneyBetweenAccounts() {
        controller.transfer(transfer("everyday", "savings", "1000.00"), "key-1");
        assertEquals(new BigDecimal("83500.00"), balance("everyday"));
        assertEquals(new BigDecimal("151000.00"), balance("savings"));
    }

    @Test
    void transferAddsDebitAndCreditActivity() {
        int before = activity().size();
        controller.transfer(transfer("everyday", "savings", "250.00"), "key-2");
        assertEquals(before + 2, activity().size());
        assertEquals(new BigDecimal("-250.00"), activity().get(0).amount());
        assertEquals(new BigDecimal("250.00"), activity().get(1).amount());
    }

    @Test
    void sameKeyAndSameRequestReturnsSameReceiptWithoutMovingMoneyTwice() {
        Map<String, String> first = controller.transfer(transfer("everyday", "savings", "500.00"), "key-3");
        Map<String, String> second = controller.transfer(transfer("everyday", "savings", "500.00"), "key-3");
        assertEquals(first.get("id"), second.get("id"));
        assertEquals(new BigDecimal("84000.00"), balance("everyday"));
    }

    @Test
    void sameKeyWithDifferentRequestIsAConflict() {
        controller.transfer(transfer("everyday", "savings", "500.00"), "key-4");
        ResponseStatusException error = assertThrows(ResponseStatusException.class,
                () -> controller.transfer(transfer("everyday", "savings", "600.00"), "key-4"));
        assertEquals(HttpStatus.CONFLICT.value(), error.getStatusCode().value());
    }

    @Test
    void insufficientBalanceIsRejected() {
        ResponseStatusException error = assertThrows(ResponseStatusException.class,
                () -> controller.transfer(transfer("everyday", "savings", "999999.00"), "key-5"));
        assertEquals(HttpStatus.BAD_REQUEST.value(), error.getStatusCode().value());
        assertEquals(new BigDecimal("84500.00"), balance("everyday"));
    }

    @Test
    void transferToTheSameAccountIsRejected() {
        ResponseStatusException error = assertThrows(ResponseStatusException.class,
                () -> controller.transfer(transfer("everyday", "everyday", "10.00"), "key-6"));
        assertEquals(HttpStatus.BAD_REQUEST.value(), error.getStatusCode().value());
    }

    @Test
    void unknownAccountIsRejected() {
        ResponseStatusException error = assertThrows(ResponseStatusException.class,
                () -> controller.transfer(transfer("everyday", "missing", "10.00"), "key-7"));
        assertEquals(HttpStatus.BAD_REQUEST.value(), error.getStatusCode().value());
    }
}
