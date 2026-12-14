# roles/

The entrypoint for a system. A role defines what a machine is: its features, services, and configuration. Each host uses one role.

Roles import modules from `modules/` and turn on the ones listed in `my.features`. Hardware details come from `hosts/`.
