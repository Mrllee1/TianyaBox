import { BadRequestException, Controller, Get, Headers, Inject } from "@nestjs/common";
import { ClientCryptoService } from "../client-crypto/client-crypto.service";
import { CatalogService } from "./catalog.service";

@Controller("/api/v1/appbox")
export class CatalogController {
  constructor(
    @Inject(CatalogService) private readonly catalog: CatalogService,
    @Inject(ClientCryptoService) private readonly crypto: ClientCryptoService
  ) {}

  @Get("catalog")
  async getCatalog(
    @Headers("x-appbox-host-runtime") version?: string,
    @Headers("x-appbox-host-capabilities") capabilityHeader?: string
  ) {
    const hostRuntime = version === undefined ? 1 : Number(version);
    if (!Number.isInteger(hostRuntime) || hostRuntime < 1 || hostRuntime > 65535) {
      throw new BadRequestException("Invalid host runtime version");
    }
    const capabilities = capabilityHeader ? capabilityHeader.split(",").map((item) => item.trim()) : [];
    if (capabilities.length > 32 || capabilities.some((item) => !/^[a-z][a-z0-9-]{0,63}$/.test(item))) {
      throw new BadRequestException("Invalid host capabilities");
    }
    return this.crypto.encryptJson(await this.catalog.getCatalog(hostRuntime, capabilities));
  }
}
