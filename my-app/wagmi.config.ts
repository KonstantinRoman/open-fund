import { createConfig, http } from 'wagmi'
import { sepolia } from 'wagmi/chains'

export const wiemConfig = createConfig({
	chains: [sepolia],
	transports: {
		[sepolia.id]: http()
	}
})