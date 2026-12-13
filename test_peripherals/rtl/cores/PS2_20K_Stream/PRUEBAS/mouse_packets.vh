  // Casos individuales: cada bit de salida y retorno a reposo.
  packet(8'h09,8'd0,8'd0,8'd0,8'h01);
  idle_check;
  packet(8'h0A,8'd0,8'd0,8'd0,8'h02);
  // Un paso positivo queda por debajo del umbral.
  packet(8'h08,8'd1,8'd0,8'd0,8'h00);
  // En el limite exacto no hay direccion, para ninguno de los signos.
  packet(8'h08,8'd80,8'd80,8'd0,8'h00);
  packet(8'h38,-8'd80,-8'd80,8'd0,8'h00);
  packet(8'h08,8'd81,8'd0,8'd0,8'h80);
  packet(8'h18,-8'd81,8'd0,8'd0,8'h40);
  packet(8'h08,8'd0,8'd81,8'd0,8'h10);
  packet(8'h28,8'd0,-8'd81,8'd0,8'h20);
  packet(8'h08,8'd0,8'd0,8'd1,8'h08);
  packet(8'h08,8'd0,8'd0,8'hFF,8'h04);
  packet(8'h08,8'd0,8'd0,8'd0,8'h00);
  packet(8'h09,8'd81,8'd0,8'd0,8'h81);
  packet(8'h38,8'hAF,8'hAF,8'hFD,8'h64);
  packet(8'h0A,8'd0,8'd81,8'd1,8'h1A);
  packet(8'h38,8'hFF,8'hB0,8'hFE,8'h04);
  idle_check;
