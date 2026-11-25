package com.example.banking;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import org.springframework.http.HttpStatus;
import org.springframework.security.web.csrf.CsrfToken;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class BankController {
    public record Account(String id, String name, String number, BigDecimal balance) {}
    public record Activity(String id, Instant date, String description, String account, BigDecimal amount) {}
    public record Transfer(@NotBlank String source, @NotBlank String destination,
            @NotNull @DecimalMin("0.01") @DecimalMax("1000000.00") @Digits(integer=7, fraction=2) BigDecimal amount) {}
    private record Receipt(Transfer request, String id) {}

    private final Map<String, Account> accounts = new LinkedHashMap<>();
    private final List<Activity> activity = new ArrayList<>();
    private final Map<String, Receipt> receipts = new LinkedHashMap<>();

    public BankController() {
        accounts.put("everyday", new Account("everyday", "Everyday account", "•••• 2048", new BigDecimal("84500.00")));
        accounts.put("savings", new Account("savings", "Savings account", "•••• 8012", new BigDecimal("150000.00")));
        activity.add(new Activity("seed-1", Instant.now().minusSeconds(86400), "Salary credit", "everyday", new BigDecimal("75000.00")));
        activity.add(new Activity("seed-2", Instant.now().minusSeconds(172800), "Grocery shopping", "everyday", new BigDecimal("-2450.00")));
        activity.add(new Activity("seed-3", Instant.now().minusSeconds(259200), "Interest credit", "savings", new BigDecimal("625.00")));
    }

    @GetMapping("/csrf")
    public Map<String, String> csrf(CsrfToken token) {
        return Map.of("token", token.getToken(), "headerName", token.getHeaderName(), "parameterName", token.getParameterName());
    }

    @GetMapping("/api/dashboard")
    public synchronized Map<String, Object> dashboard() {
        return Map.of("name", "Alex Morgan", "accounts", List.copyOf(accounts.values()), "activity", List.copyOf(activity));
    }

    @PostMapping("/api/transfers")
    public synchronized Map<String, String> transfer(@Valid @RequestBody Transfer transfer,
            @RequestHeader("Idempotency-Key") @Size(min=1, max=100) String key) {
        Receipt previous = receipts.get(key);
        if (previous != null) {
            if (!previous.request().equals(transfer)) {
                throw new ResponseStatusException(HttpStatus.CONFLICT, "This request key was already used.");
            }
            return Map.of("id", previous.id());
        }
        Account source = accounts.get(transfer.source());
        Account destination = accounts.get(transfer.destination());
        if (source == null || destination == null || source.id().equals(destination.id())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Choose two different accounts.");
        }
        if (source.balance().compareTo(transfer.amount()) < 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Insufficient available balance.");
        }
        if (receipts.size() >= 1000) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Demo transfer limit reached. Restart to reset.");
        }
        String id = UUID.randomUUID().toString();
        accounts.put(source.id(), new Account(source.id(), source.name(), source.number(), source.balance().subtract(transfer.amount())));
        accounts.put(destination.id(), new Account(destination.id(), destination.name(), destination.number(), destination.balance().add(transfer.amount())));
        Instant now = Instant.now();
        activity.add(0, new Activity(id + "-credit", now, "Transfer from " + source.name(), destination.id(), transfer.amount()));
        activity.add(0, new Activity(id + "-debit", now, "Transfer to " + destination.name(), source.id(), transfer.amount().negate()));
        receipts.put(key, new Receipt(transfer, id));
        return Map.of("id", id);
    }
}
