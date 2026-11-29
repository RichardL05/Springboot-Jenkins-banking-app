package com.example.banking;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.core.userdetails.User;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.provisioning.InMemoryUserDetailsManager;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
public class SecurityConfiguration {
    @Bean
    UserDetailsService users(@Value("${demo.password}") String password) {
        return new InMemoryUserDetailsManager(User.withUsername("demo")
                .password(new BCryptPasswordEncoder().encode(password)).roles("USER").build());
    }

    @Bean
    BCryptPasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    SecurityFilterChain security(HttpSecurity http) throws Exception {
        return http.authorizeHttpRequests(auth -> auth
                    .requestMatchers("/login.html", "/style.css", "/login.js", "/csrf", "/actuator/health", "/error").permitAll()
                    .anyRequest().authenticated())
                .formLogin(form -> form.loginPage("/login.html").loginProcessingUrl("/login")
                    .defaultSuccessUrl("/", true).failureUrl("/login.html?error").permitAll())
                .logout(logout -> logout.logoutSuccessUrl("/login.html?logout"))
                .exceptionHandling(errors -> errors.defaultAuthenticationEntryPointFor(
                    (request, response, exception) -> response.sendError(401),
                    request -> request.getRequestURI().startsWith("/api/")))
                .build();
    }
}
