rec {
  # Keys
  hosts = {
    fischl = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDCFFJFcaGtTPeoI+A9MjZvyqIdrsZBIw7MOD4S7hQyJ" ];
    focalors = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM9elJzxtHicXWL+okluqOjCJ/ZcMlAuPqH/WyTnjfeW" ];
    furina = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOqianG6ZE67Tpy65/JlvUNJhQc7V4tK1UetkveKV6O3" ];
    jahoda = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBEOGfpFFrlBGu9ui/XWMhB4NxLcS1MNuL/ozxDYAhTZ" ];
    lumine = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICLgMH2GQZCfmXV2I4jlVHsM6PYiitT9hPRNhX40amKE" ];
    nahida = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAID+oF/2GvNR5Adz0y6RiNTg8UrcneQSEWualML5wAwer" ];
    odette = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH2tLJh/Rdy/c/a5ZIblX90ZHHmrOBTOumzEonvs8gGa" ];
    paimon = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFljYcA+U1awv/K4xHx9pr8+WVH/YDAN73nPlEhE3zJr" ];
    raiden-ei = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICN2p1B/bIyYgpHlC6L1ifrGG8+OX1CP+NJrs+nSgH0i" ];
    sandrone = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO4U+fGTGOdZuSx9LO/ZbjwGQEadmArSd+pCXJ7JcncM" ];
    wanderer = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILfDqA0dXPP7KLMLNNqSECrJ21mdspNotYqe1gkaJ7Kg" ];
    xianyun = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDmOBQu1zv4bsSMw7uVvYkFhGz+jOUXwgJLOe8wAVz0P" ];
    zibai = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBz7WFyT4JCS8LkOnNhwBcaWuFnap1/x4VJFqBz4vXnP" ];
  };

  # Age recipients derived from `hosts` via `ssh-to-age` (verified by `secrets check`).
  hostAge = {
    fischl = "age1cpczjrcpde42ejyly34hez3dujj7uh9876l394sghmllcrrne58qwm0fle";
    focalors = "age1knaylhuawn4g8xduydrph00v32eg6lc8xcd93uu4tm0tw92y0arslqnw5v";
    furina = "age1jqt0zj2t4g4gje3vx90dwff5cnm6ttvq05j8hcchxlxhh065xe7skfp9as";
    jahoda = "age13lvf32h446hjz95mcfuzwpe3fwmgexuws8kmmvawhruwlcqch4wqxkxrdp";
    lumine = "age1c00mjvcpttmqyqgw7qn2tvpz20d4qzjql04h3cmg4ra3l73d2vkqhat6uh";
    nahida = "age1sv7k78q0t6ezp4rdsqfdsghzt8l0ta7ccjvcs0glay8qhfj2geaqkx7j3p";
    odette = "age1jkvv5ehthe2jprgj6fmwrkzj3yn9z8rh008yy2nts5gjg72sgdmq8s3jca";
    paimon = "age1hxhsmkyhumkmeqfzrwcru08zm7kynae2q9amqksfju0j3dta64asyqrpkn";
    raiden-ei = "age1ahkxk633vpadq35384l8qr66r4u5udlwkq0aav0j7fm9hutwxeaq09gycx";
    sandrone = "age1j9mtcl7wcqa4fl0t0298x06zc8wlkrq3e6us7kh67qe028xgavfs7dzzhe";
    wanderer = "age10eydhz4ye6y70kqj0qm95c7clk0xy4mnn4hsgywm4dtq8hwnvstqstunqe";
    xianyun = "age1qxvd2h9zqt2engu6n7kvxzexg3hx53457qdpnv043ftmzrspp5qqh7dj3a";
    zibai = "age1elg7cj0cntdgwj8z5rk62qlfu9t9shwz7x46d9xpust0dvr3qu3se6twh9";
  };

  users = {
    codgi = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM/Mohin9ceHn6zpaRYWi3LeATeXI7ydiMrP3RsglZ2r" ];
    shijiazhang = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOfYD3BnzqBK6FsxldFzSgwIWNBlfySRVI6dw7KQfGcn"
    ];
  };

  loginKeys = {
    codgi = users.codgi ++ [
      # Secure Enclave key on furina
      "sk-ecdsa-sha2-nistp256@openssh.com AAAAInNrLWVjZHNhLXNoYTItbmlzdHAyNTZAb3BlbnNzaC5jb20AAAAIbmlzdHAyNTYAAABBBOUwhW9s2miIEdEICF3d/QWjNQiBs90q89JbK/nIENWDRM0D9nirU/couH1AmlI3L+v9xDgibqHcqzg3rt85He8AAAAEc3NoOg=="
    ];
    shijiazhang = users.shijiazhang;
  };

}
