# Goals

## Active — Close today's gaps in start-up dependencies and alerting

- [x] Every module of ours that uses PostgreSQL or Redis declares it through the provider's option.
- [ ] nginx starts on every host while no name can be resolved.
- [ ] No host logs an ordering cycle when it starts or shuts down.
- [ ] No service starts on an empty directory because its pool is missing.
- [ ] A service that should run but does not causes a notification, also when paimon itself is down.
